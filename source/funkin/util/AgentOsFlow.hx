package funkin.util;

import flixel.FlxG;
import funkin.ui.title.TitleState;
import funkin.ui.mainmenu.MainMenuState;
import funkin.ui.story.StoryMenuState;
import funkin.ui.story.VersusCharacterSelectSubState;
import funkin.play.PlayState;

/**
 * Drives the normal UI flow via OS-level keyboard injection (SendInput).
 * This is intended for automated verification on Windows desktop builds.
 */
@:nullSafety
class AgentOsFlow
{
  public static var enabled(default, null):Bool = false;

  static var _step:Int = 0;
  static var _nextAt:Float = 0;
  static var _pendingUpVK:Int = -1;
  static var _pendingUpAt:Float = 0;
  static var _pendingMinHoldUntil:Float = 0;

  public static function enableVersusOsFlow():Void
  {
    enabled = true;
    _step = 0;
    _nextAt = 0;
    _pendingUpVK = -1;
    _pendingUpAt = 0;
    _pendingMinHoldUntil = 0;
    TutorialInputDebugLog.debugSessionLog("HOF0", "AgentOsFlow.enableVersusOsFlow", "flow_enabled", {});
  }

  public static function update():Void
  {
    if (!enabled) return;

    var now = FlxG.game.ticks / 1000.0;
    if (_pendingUpVK != -1 && now >= _pendingUpAt)
    {
      var shouldRelease = now >= _pendingMinHoldUntil;
      // If possible, wait until Flixel reports the key as pressed at least once.
      if (_pendingUpVK == 0x0D) shouldRelease = shouldRelease && FlxG.keys.pressed.ENTER;
      if (_pendingUpVK == 0x28) shouldRelease = shouldRelease && FlxG.keys.pressed.DOWN;
      if (!shouldRelease)
      {
        _pendingUpAt = now + 0.02;
        return;
      }

      // #region agent log
      var sentUp = WinInput.keyUp(_pendingUpVK);
      var errUp = WinInput.getLastErrorCode();
      trace('[AgentOsFlow] keyUp vk=' + _pendingUpVK + ' sent=' + sentUp + ' err=' + errUp);
      TutorialInputDebugLog.debugSessionLog("HOFK", "AgentOsFlow.update", "vk_up", {
        vk: _pendingUpVK,
        sentUp: sentUp,
        errUp: errUp,
        flxEnterPressed: FlxG.keys.pressed.ENTER,
        flxDownPressed: FlxG.keys.pressed.DOWN
      });
      // #endregion agent log
      _pendingUpVK = -1;
      _pendingUpAt = 0;
      _pendingMinHoldUntil = 0;
    }
    if (_nextAt != 0 && now < _nextAt) return;

    // Prefer reacting to current state/substate instead of hard-coded timings.
    var state = FlxG.state;
    var sub = state.subState;

    // Title: press Enter to continue to Main Menu.
    if (Std.isOfType(state, TitleState))
    {
      var t:TitleState = cast state;
      // #region agent log
      TutorialInputDebugLog.debugSessionLog("HOF1", "AgentOsFlow.update", "at_title", {
        step: _step,
        skippedIntro: Reflect.field(t, "skippedIntro"),
        transitioning: Reflect.field(t, "transitioning"),
        initialized: TitleState.initialized
      });
      // #endregion agent log

      // TitleState needs: press Enter once to skip intro, then press again to transition.
      if (_step == 0)
      {
        tapVKDown(0x59, "Y", now);
        _nextAt = now + 0.25;
        return;
      }
      // Once intro is skipped, keep nudging Enter until we leave TitleState.
      var skipped:Bool = false;
      try skipped = cast Reflect.field(t, "skippedIntro") catch (_:Dynamic) {}
      if (skipped)
      {
        _step = 1;
        tapVKDown(0x0D, "ENTER", now);
        _nextAt = now + 0.35;
        return;
      }
      return;
    }

    // Main Menu: move to "versus" then accept.
    if (Std.isOfType(state, MainMenuState))
    {
      var cur:String = "";
      try cur = cast Reflect.field(state, "_agentDebugLastMenuItem") catch (_:Dynamic) {}
      // #region agent log
      TutorialInputDebugLog.debugSessionLog("HOF1", "AgentOsFlow.update", "at_mainmenu", {step: _step, selection: cur});
      // #endregion agent log

      if (cur != "versus")
      {
        tapVKDown(0x28, "DOWN", now);
        _nextAt = now + 0.28;
        return;
      }

      // On "versus": accept.
      tapVKDown(0x0D, "ENTER", now);
      _step = 3;
      _nextAt = now + 0.6;
      return;
    }

    // Story Menu (versus campaign): accept the level.
    if (Std.isOfType(state, StoryMenuState))
    {
      if (_step == 3)
      {
        TutorialInputDebugLog.debugSessionLog("HOF1", "AgentOsFlow.update", "at_storymenu_accept", {});
        tapVK(0x0D, "ENTER");
        _step = 4;
        _nextAt = now + 0.8;
      }
      return;
    }

    // Character select substate: accept to start.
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

    // Once in PlayState, run the existing OS-level gameplay key test and exit.
    if (Std.isOfType(state, PlayState))
    {
      if (_step == 5)
      {
        TutorialInputDebugLog.debugSessionLog("HOF2", "AgentOsFlow.update", "at_playstate_trigger_os_test", {});
        PlayState.agentVersusOsTestRequested = true;
        _step = 6;
        _nextAt = now + 0.5;
      }
      if (_step >= 6)
      {
        // Let PlayState own the rest (it exits the process).
      }
      return;
    }
  }

  static inline function tapVK(vk:Int, name:String):Void
  {
    // #region agent log
    tapVKDown(vk, name, FlxG.game.ticks / 1000.0);
    // #endregion agent log
  }

  static inline function tapVKDown(vk:Int, name:String, now:Float):Void
  {
    if (_pendingUpVK != -1) return; // avoid overlapping key presses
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

