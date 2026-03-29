package funkin.util;

import flixel.FlxG;
import funkin.ui.title.TitleState;
import funkin.ui.mainmenu.MainMenuState;
import funkin.ui.story.StoryMenuState;
import funkin.ui.story.VersusCharacterSelectSubState;
import funkin.play.PlayState;

/**
 * Drives the normal UI flow via OS-level keyboard injection (SendInput).
 * Intended for automated verification on Windows desktop builds.
 *
 * Enable with CLI: `--agent-versus-os-flow` or `--agent-versus-os-flow-stay` (see `InitState.startGameNormally`).
 * `MusicBeatState.update` calls `AgentOsFlow.update()` each frame when on Windows cpp.
 */
@:nullSafety
class AgentOsFlow
{
  public static var enabled(default, null):Bool = false;

  /**
   * When false (e.g. `--agent-versus-os-flow-stay`), automation stops after reaching `PlayState`
   * and does not run `PlayState.agentVersusOsTest` / `Sys.exit`.
   */
  static var _runGameplayOsTest:Bool = true;

  /** Title sequence: 0 = skip intro (ENTER), 1 = start transition (ENTER), 2 = skip wait (ENTER). */
  static var _titleSubStep:Int = 0;

  static var _step:Int = 0;
  static var _nextAt:Float = 0;
  static var _pendingUpVK:Int = -1;
  static var _pendingUpAt:Float = 0;
  static var _pendingMinHoldUntil:Float = 0;

  /** Cap main-menu DOWN spam if layout differs (e.g. upgrade row). */
  static var _mainMenuDownCount:Int = 0;
  static final MAIN_MENU_DOWN_MAX:Int = 24;

  /**
   * @param runGameplayOsTest If true (default), after load into versus `PlayState`, request `agentVersusOsTest` (then process exits). If false, stop automation once gameplay starts.
   */
  public static function enableVersusOsFlow(runGameplayOsTest:Bool = true):Void
  {
    enabled = true;
    _runGameplayOsTest = runGameplayOsTest;
    _titleSubStep = 0;
    _step = 0;
    _nextAt = 0;
    _pendingUpVK = -1;
    _pendingUpAt = 0;
    _pendingMinHoldUntil = 0;
    _mainMenuDownCount = 0;
    TutorialInputDebugLog.debugSessionLog("HOF0", "AgentOsFlow.enableVersusOsFlow", "flow_enabled", {runGameplayOsTest: _runGameplayOsTest});
  }

  public static function update():Void
  {
    if (!enabled) return;

    var now = FlxG.game.ticks / 1000.0;

    // Finish pending key-up (with timeout so we never deadlock if Flixel never sees the key).
    if (_pendingUpVK != -1 && now >= _pendingUpAt)
    {
      var minOk = now >= _pendingMinHoldUntil;
      var flixelSeesDown = true;
      if (_pendingUpVK == 0x0D)
        flixelSeesDown = FlxG.keys.pressed.ENTER;
      else if (_pendingUpVK == 0x28)
        flixelSeesDown = FlxG.keys.pressed.DOWN;
      var forceRelease = now >= _pendingMinHoldUntil + 0.55;
      var shouldRelease = minOk && (flixelSeesDown || forceRelease);

      if (!shouldRelease)
      {
        _pendingUpAt = now + 0.02;
        return;
      }

      var sentUp = WinInput.keyUp(_pendingUpVK);
      var errUp = WinInput.getLastErrorCode();
      trace('[AgentOsFlow] keyUp vk=' + _pendingUpVK + ' sent=' + sentUp + ' err=' + errUp);
      TutorialInputDebugLog.debugSessionLog("HOFK", "AgentOsFlow.update", "vk_up", {
        vk: _pendingUpVK,
        sentUp: sentUp,
        errUp: errUp,
        flxEnterPressed: FlxG.keys.pressed.ENTER,
        flxDownPressed: FlxG.keys.pressed.DOWN,
        forced: forceRelease && !flixelSeesDown
      });
      _pendingUpVK = -1;
      _pendingUpAt = 0;
      _pendingMinHoldUntil = 0;
    }

    if (_nextAt != 0 && now < _nextAt)
      return;

    var state = FlxG.state;
    var sub = state.subState;

    // --- Title: in-process confirms (SendInput ENTER often never reaches FlxG.keys on Windows/SDL) ---
    if (Std.isOfType(state, TitleState))
    {
      var t:TitleState = cast state;
      var skipped = t.agentOsFlow_getSkippedIntro();
      var transitioning = t.agentOsFlow_getTransitioning();

      TutorialInputDebugLog.debugSessionLog("HOF1", "AgentOsFlow.update", "at_title", {
        titleSubStep: _titleSubStep,
        skippedIntro: skipped,
        transitioning: transitioning,
        initialized: TitleState.initialized,
        synthetic: true
      });

      if (!TitleState.initialized)
      {
        _nextAt = now + 0.12;
        return;
      }

      switch (_titleSubStep)
      {
        case 0:
          if (!skipped)
          {
            t.syntheticConfirmPress();
            _nextAt = now + 0.28;
            return;
          }
          _titleSubStep = 1;
          _nextAt = now + 0.08;
          return;

        case 1:
          if (skipped && !transitioning)
          {
            t.syntheticConfirmPress();
            _nextAt = now + 0.35;
            return;
          }
          if (skipped && transitioning)
          {
            _titleSubStep = 2;
            _nextAt = now + 0.08;
            return;
          }
          _nextAt = now + 0.12;
          return;

        case 2:
          if (transitioning)
          {
            t.syntheticConfirmPress();
            _titleSubStep = 3;
            _nextAt = now + 0.35;
            return;
          }
          _nextAt = now + 0.12;
          return;

        default:
          _nextAt = now + 0.15;
          return;
      }
    }

    // --- Main menu: move to "versus" then ACCEPT ---
    if (Std.isOfType(state, MainMenuState))
    {
      if (_step < 2)
        _step = 2;

      var cur:String = "";
      try
        cur = cast Reflect.field(state, "_agentDebugLastMenuItem")
      catch (_:Dynamic) {}

      TutorialInputDebugLog.debugSessionLog("HOF1", "AgentOsFlow.update", "at_mainmenu", {step: _step, selection: cur, downCount: _mainMenuDownCount});

      if (cur != "versus")
      {
        if (_mainMenuDownCount >= MAIN_MENU_DOWN_MAX)
        {
          trace('[AgentOsFlow] Main menu: could not find "versus" after ' + MAIN_MENU_DOWN_MAX + ' DOWN; check menu layout / save remember index.');
          _nextAt = now + 0.5;
          return;
        }
        _mainMenuDownCount++;
        tapVKDown(0x28, "DOWN", now);
        _nextAt = now + 0.28;
        return;
      }

      _mainMenuDownCount = 0;
      tapVKDown(0x0D, "ENTER", now);
      _step = 3;
      _nextAt = now + 0.65;
      return;
    }

    // --- Versus character select must run before generic StoryMenuState (parent always returns early otherwise) ---
    if (sub != null && Std.isOfType(sub, VersusCharacterSelectSubState))
    {
      if (_step == 4)
      {
        TutorialInputDebugLog.debugSessionLog("HOF1", "AgentOsFlow.update", "at_character_select_accept", {});
        tapVK(0x0D, "ENTER");
        _step = 5;
        _nextAt = now + 1.0;
      }
      return;
    }

    // --- Story / Versus week menu: confirm current level (versus campaign) ---
    if (Std.isOfType(state, StoryMenuState))
    {
      if (_step == 3 && sub == null)
      {
        TutorialInputDebugLog.debugSessionLog("HOF1", "AgentOsFlow.update", "at_storymenu_accept", {});
        tapVK(0x0D, "ENTER");
        _step = 4;
        _nextAt = now + 0.85;
      }
      return;
    }

    // --- Gameplay: optional OS key smoke test (CI) or hand off to player (stay mode) ---
    if (Std.isOfType(state, PlayState))
    {
      if (_step == 5)
      {
        if (_runGameplayOsTest)
        {
          TutorialInputDebugLog.debugSessionLog("HOF2", "AgentOsFlow.update", "at_playstate_trigger_os_test", {});
          PlayState.agentVersusOsTestRequested = true;
          _step = 6;
          _nextAt = now + 0.5;
        }
        else
        {
          trace('[AgentOsFlow] Versus PlayState reached; automation disabled (stay mode).');
          TutorialInputDebugLog.debugSessionLog("HOF2", "AgentOsFlow.update", "at_playstate_stay_mode", {});
          enabled = false;
          _step = 6;
        }
      }
      return;
    }
  }

  static inline function tapVK(vk:Int, name:String):Void
  {
    tapVKDown(vk, name, FlxG.game.ticks / 1000.0);
  }

  static inline function tapVKDown(vk:Int, name:String, now:Float):Void
  {
    if (_pendingUpVK != -1)
      return;

    var fg = WinInput.getForegroundWindowHandle();
    var sentDown = WinInput.keyDown(vk);
    var errDown = WinInput.getLastErrorCode();
    trace('[AgentOsFlow] keyDown ' + name + ' vk=' + vk + ' sent=' + sentDown + ' err=' + errDown + ' fg=' + fg);
    TutorialInputDebugLog.debugSessionLog("HOFK", "AgentOsFlow.tapVKDown", "vk_down", {
      vk: vk,
      key: name,
      foreground: fg,
      sentDown: sentDown,
      errDown: errDown,
      flxEnterPressed: FlxG.keys.pressed.ENTER,
      flxDownPressed: FlxG.keys.pressed.DOWN
    });
    _pendingUpVK = vk;
    _pendingMinHoldUntil = now + 0.12;
    _pendingUpAt = now + 0.12;
  }
}
