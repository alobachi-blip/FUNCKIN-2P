package funkin.input;

import flixel.FlxG;
import flixel.input.FlxInput;
import flixel.input.FlxInput.FlxInputState;
import flixel.input.FlxKeyManager;
import flixel.input.gamepad.FlxGamepad;
import flixel.input.gamepad.FlxGamepadInputID;
import flixel.input.keyboard.FlxKey;
import flixel.input.keyboard.FlxKeyboard.FlxKeyInput;
import flixel.input.keyboard.FlxKeyList;
import flixel.util.FlxSignal.FlxTypedSignal;
import funkin.play.notes.NoteDirection;
import funkin.util.FlxGamepadUtil;
import funkin.util.InputUtil;
import funkin.util.TutorialInputDebugLog;
import funkin.input.Controls.Device;
import haxe.Int64;
import lime.ui.Gamepad as LimeGamepad;
import lime.ui.GamepadAxis as LimeGamepadAxis;
import lime.ui.GamepadButton as LimeGamepadButton;
import lime.ui.KeyCode;
import lime.ui.KeyModifier;
import openfl.events.KeyboardEvent;
import openfl.ui.Keyboard;

/**
 * A precise input manager that:
 * - Records the exact timestamp of when a key was pressed or released
 * - Only records key presses for keys bound to game inputs (up/down/left/right)
 */
class PreciseInputManager extends FlxKeyManager<FlxKey, PreciseInputList>
{
  public static var instance(get, null):PreciseInputManager;

  static function get_instance():PreciseInputManager
  {
    return instance ?? (instance = new PreciseInputManager());
  }

  static final DIRECTIONS:Array<NoteDirection> = [NoteDirection.LEFT, NoteDirection.DOWN, NoteDirection.UP, NoteDirection.RIGHT];

  public var onInputPressed:FlxTypedSignal<PreciseInputEvent->Void>;
  public var onInputReleased:FlxTypedSignal<PreciseInputEvent->Void>;

  /**
   * The list of keys that are bound to game inputs (up/down/left/right).
   */
  var _keyList:Array<FlxKey>;

  /**
   * The direction that a given key is bound to.
   */
  var _keyListDir:Map<FlxKey, NoteDirection>;

  /**
   * A FlxGamepadID->Array<FlxGamepadInputID>, with FlxGamepadInputID being the counterpart to FlxKey.
   */
  var _buttonList:Map<Int, Array<FlxGamepadInputID>>;

  var _buttonListArray:Array<FlxInput<FlxGamepadInputID>>;

  var _buttonListMap:Map<Int, Map<FlxGamepadInputID, FlxInput<FlxGamepadInputID>>>;

  /**
   * A FlxGamepadID->FlxGamepadInputID->NoteDirection, with FlxGamepadInputID being the counterpart to FlxKey.
   */
  var _buttonListDir:Map<Int, Map<FlxGamepadInputID, NoteDirection>>;

  /**
   * The timestamp at which a given note direction was last pressed.
   */
  var _dirPressTimestamps:Map<NoteDirection, Int64>;

  /**
   * The timestamp at which a given note direction was last released.
   */
  var _dirReleaseTimestamps:Map<NoteDirection, Int64>;

  var _deviceBinds:Map<FlxGamepad,
    {
      onButtonDown:LimeGamepadButton->Int64->Void,
      onButtonUp:LimeGamepadButton->Int64->Void
    }>;

  /** Keys we've seen as down from OS key events; used to dispatch exactly once per press (avoids relying on FlxInput.justPressed which can be false if Flixel already set the key pressed). */
  var _keysHeldFromOs:Map<Int, Bool> = [];

  // --- Input debug (for tutorial / comparing raw vs bound) ---
  var _debugHasPreciseKeyEvents:Bool = false;
  var _debugLastRawKey:Int = -1;
  var _debugLastRawKeyAccepted:Bool = false;
  var _debugLastRawButton:Int = -1;
  var _debugLastRawGamepadId:Int = -1;
  var _debugLastRawButtonAccepted:Bool = false;

  public function new()
  {
    super(PreciseInputList.new);

    _deviceBinds = [];

    _keyList = [];
    // _keyListMap
    // _keyListArray
    _keyListDir = new Map<FlxKey, NoteDirection>();

    _buttonList = [];
    _buttonListMap = [];
    _buttonListArray = [];
    _buttonListDir = new Map<Int, Map<FlxGamepadInputID, NoteDirection>>();

    _dirPressTimestamps = new Map<NoteDirection, Int64>();
    _dirReleaseTimestamps = new Map<NoteDirection, Int64>();

    // Keyboard (Lime 8.3.1 may lack onKeyDownPrecise; fallback to onKeyDown/onKeyUp)
    FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyDownFallback);
    FlxG.stage.removeEventListener(KeyboardEvent.KEY_UP, onKeyUpFallback);
    var w = FlxG.stage.application.window;
    _debugHasPreciseKeyEvents = Reflect.hasField(w, "onKeyDownPrecise");
    if (_debugHasPreciseKeyEvents)
    {
      Reflect.field(w, "onKeyDownPrecise").add(handleKeyDown);
      Reflect.field(w, "onKeyUpPrecise").add(handleKeyUp);
    }
    else
    {
      FlxG.stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyDownFallback);
      FlxG.stage.addEventListener(KeyboardEvent.KEY_UP, onKeyUpFallback);
    }

    preventDefaultKeys = getPreventDefaultKeys();

    onInputPressed = new FlxTypedSignal<PreciseInputEvent->Void>();
    onInputReleased = new FlxTypedSignal<PreciseInputEvent->Void>();
  }

  public static function getKeysForDirection(controls:Controls, noteDirection:NoteDirection)
  {
    return switch (noteDirection)
    {
      case NoteDirection.LEFT: controls.getKeysForAction(NOTE_LEFT);
      case NoteDirection.DOWN: controls.getKeysForAction(NOTE_DOWN);
      case NoteDirection.UP: controls.getKeysForAction(NOTE_UP);
      case NoteDirection.RIGHT: controls.getKeysForAction(NOTE_RIGHT);
    };
  }

  public static function getButtonsForDirection(controls:Controls, noteDirection:NoteDirection)
  {
    return switch (noteDirection)
    {
      case NoteDirection.LEFT: controls.getButtonsForAction(NOTE_LEFT);
      case NoteDirection.DOWN: controls.getButtonsForAction(NOTE_DOWN);
      case NoteDirection.UP: controls.getButtonsForAction(NOTE_UP);
      case NoteDirection.RIGHT: controls.getButtonsForAction(NOTE_RIGHT);
    };
  }

  /**
   * Convert from int to Int64.
   */
  static final NS_PER_MS:Int64 = Constants.NS_PER_MS;

  /**
   * Returns a precise timestamp, measured in nanoseconds.
   * Timestamp is only useful for comparing against other timestamps.
   *
   * @return Int64
   */
  public static function getCurrentTimestamp():Int64
  {
    #if html5
    // NOTE: This timestamp isn't that precise on standard HTML5 builds.
    // This is because of browser safeguards against timing attacks.
    // See https://web.dev/coop-coep to enable headers which allow for more precise timestamps.
    return haxe.Int64.fromFloat(js.Browser.window.performance.now()) * NS_PER_MS;
    #elseif cpp
    return haxe.Int64.ofInt(lime.system.System.getTimer()) * NS_PER_MS;
    #else
    throw "Eric didn't implement precise timestamps on this platform!";
    #end
  }

  static function getPreventDefaultKeys():Array<FlxKey>
  {
    return FlxG.keys.preventDefaultKeys;
  }

  /**
   * Call this whenever the user's inputs change.
   */
  public function initializeKeys(controls:Controls):Void
  {
    clearKeys();

    for (noteDirection in DIRECTIONS)
    {
      var keys = getKeysForDirection(controls, noteDirection);
      for (key in keys)
      {
        var input = new FlxKeyInput(key);
        _keyList.push(key);
        _keyListArray.push(input);
        _keyListMap.set(key, input);
        _keyListDir.set(key, noteDirection);
      }
    }
  }

  public function initializeButtons(controls:Controls, gamepad:FlxGamepad):Void
  {
    clearButtons();

    var limeGamepad = FlxGamepadUtil.getLimeGamepad(gamepad);
    var callbacks = {
      onButtonDown: handleButtonDown.bind(gamepad),
      onButtonUp: handleButtonUp.bind(gamepad)
    };
    if (Reflect.hasField(limeGamepad, "onButtonDownPrecise"))
    {
      Reflect.field(limeGamepad, "onButtonDownPrecise").add(callbacks.onButtonDown);
      Reflect.field(limeGamepad, "onButtonUpPrecise").add(callbacks.onButtonUp);
    }

    for (noteDirection in DIRECTIONS)
    {
      var buttons = getButtonsForDirection(controls, noteDirection);
      for (button in buttons)
      {
        var input = new FlxInput<FlxGamepadInputID>(button);

        var buttonListEntry = _buttonList.get(gamepad.id);
        if (buttonListEntry == null) _buttonList.set(gamepad.id, buttonListEntry = []);
        buttonListEntry.push(button);

        _buttonListArray.push(input);

        var buttonListMapEntry = _buttonListMap.get(gamepad.id);
        if (buttonListMapEntry == null) _buttonListMap.set(gamepad.id, buttonListMapEntry = new Map<FlxGamepadInputID, FlxInput<FlxGamepadInputID>>());
        buttonListMapEntry.set(button, input);

        var buttonListDirEntry = _buttonListDir.get(gamepad.id);
        if (buttonListDirEntry == null) _buttonListDir.set(gamepad.id, buttonListDirEntry = new Map<FlxGamepadInputID, NoteDirection>());
        buttonListDirEntry.set(button, noteDirection);
      }
    }
  }

  /**
   * Get the time, in nanoseconds, since the given note direction was last pressed.
   * @param noteDirection The note direction to check.
   * @return An Int64 representing the time since the given note direction was last pressed.
   */
  public function getTimeSincePressed(noteDirection:NoteDirection):Int64
  {
    return getCurrentTimestamp() - _dirPressTimestamps.get(noteDirection);
  }

  /**
   * Get the time, in nanoseconds, since the given note direction was last released.
   * @param noteDirection The note direction to check.
   * @return An Int64 representing the time since the given note direction was last released.
   */
  public function getTimeSinceReleased(noteDirection:NoteDirection):Int64
  {
    return getCurrentTimestamp() - _dirReleaseTimestamps.get(noteDirection);
  }

  // TODO: Why doesn't this work?
  // @:allow(funkin.input.PreciseInputManager.PreciseInputList)
  public function getInputByKey(key:FlxKey):FlxKeyInput
  {
    return _keyListMap.get(key);
  }

  public function getInputByButton(gamepad:FlxGamepad, button:FlxGamepadInputID):FlxInput<FlxGamepadInputID>
  {
    return _buttonListMap.get(gamepad.id).get(button);
  }

  public function getDirectionForKey(key:FlxKey):NoteDirection
  {
    return _keyListDir.get(key);
  }

  public function getDirectionForButton(gamepad:FlxGamepad, button:FlxGamepadInputID):NoteDirection
  {
    return _buttonListDir.get(gamepad.id).get(button);
  }

  function getButton(gamepad:FlxGamepad, button:FlxGamepadInputID):FlxInput<FlxGamepadInputID>
  {
    return _buttonListMap.get(gamepad.id).get(button);
  }

  function updateButtonStates(gamepad:FlxGamepad, button:FlxGamepadInputID, down:Bool):Void
  {
    var input = getButton(gamepad, button);
    if (input == null) return;

    if (down)
    {
      input.press();
    }
    else
    {
      input.release();
    }
  }

  function handleKeyDown(keyCode:KeyCode, _:KeyModifier, timestamp:Int64):Void
  {
    var key:FlxKey = convertKeyCode(keyCode);
    _debugLastRawKey = key;
    var accepted = (_keyList.indexOf(key) != -1);
    _debugLastRawKeyAccepted = accepted;
    // #region agent log
    TutorialInputDebugLog.agentLog("H1", "PreciseInputManager.handleKeyDown", "OS key (precise)", {keyCode: cast keyCode, key: cast key, accepted: accepted, boundCount: _keyList.length});
    // #endregion agent log
    TutorialInputDebugLog.logOsKey(cast keyCode, InputUtil.format(key, Device.Keys), accepted);
    if (_keyList.indexOf(key) == -1) return;

    // TODO: Remove this line with SDL3 when timestamps change meaning.
    // This is because SDL3's timestamps are measured in nanoseconds, not milliseconds.
    timestamp *= Constants.NS_PER_MS; // 18126000000 38367000000
    // timestamp -= globalOffset * Constants.NS_PER_MS;
    // trace(timestamp);
    updateKeyStates(key, true);

    // Dispatch on first key-down from OS (don't rely on FlxInput.justPressed: Flixel may already have set key pressed so justPressed stays false).
    var keyInt = cast key;
    var isNewPress = !_keysHeldFromOs.exists(keyInt);
    if (isNewPress) _keysHeldFromOs.set(keyInt, true);
    // #region agent log
    var jp = getInputByKey(key)?.justPressed ?? false;
    TutorialInputDebugLog.debugSessionLog("H1", "PreciseInputManager.handleKeyDown", "after_updateKeyStates", {key: keyInt, justPressed: jp, isNewPress: isNewPress, willDispatch: isNewPress});
    // #endregion agent log
    if (isNewPress)
    {
      var dir = getDirectionForKey(key);
      // #region agent log
      TutorialInputDebugLog.agentLog("H2", "PreciseInputManager.handleKeyDown", "dispatch to queue", {direction: dir.name});
      TutorialInputDebugLog.debugSessionLog("H2", "PreciseInputManager.handleKeyDown", "dispatched", {direction: dir.name});
      // #endregion agent log
      TutorialInputDebugLog.logGameAccepted(InputUtil.format(key, Device.Keys), dir);
      onInputPressed.dispatch({
        noteDirection: dir,
        timestamp: timestamp,
        keyCode: keyCode
      });
      _dirPressTimestamps.set(dir, timestamp);
    }
  }

  function handleKeyUp(keyCode:KeyCode, _:KeyModifier, timestamp:Int64):Void
  {
    var key:FlxKey = convertKeyCode(keyCode);
    if (_keyList.indexOf(key) == -1) return;
    _keysHeldFromOs.remove(cast key);

    // TODO: Remove this line with SDL3 when timestamps change meaning.
    // This is because SDL3's timestamps ar e measured in nanoseconds, not milliseconds.
    timestamp *= Constants.NS_PER_MS;

    updateKeyStates(key, false);

    if (getInputByKey(key)?.justReleased ?? false)
    {
      onInputReleased.dispatch({
        noteDirection: getDirectionForKey(key),
        timestamp: timestamp,
        keyCode: keyCode
      });
      _dirReleaseTimestamps.set(getDirectionForKey(key), timestamp);
    }
  }

  function onKeyDownFallback(e:KeyboardEvent):Void
  {
    var keyCode:KeyCode = cast e.keyCode;
    var key:FlxKey = convertKeyCode(keyCode);
    _debugLastRawKey = key;
    var accepted = (_keyList.indexOf(key) != -1);
    _debugLastRawKeyAccepted = accepted;
    // #region agent log
    TutorialInputDebugLog.agentLog("H1", "PreciseInputManager.onKeyDownFallback", "OS key (fallback)", {keyCode: e.keyCode, key: cast key, accepted: accepted, boundCount: _keyList.length});
    // #endregion agent log
    TutorialInputDebugLog.logOsKey(e.keyCode, InputUtil.format(key, Device.Keys), accepted);
    if (_keyList.indexOf(key) == -1) return;
    var timestamp = getCurrentTimestamp();
    updateKeyStates(key, true);
    var keyInt = cast key;
    var isNewPress = !_keysHeldFromOs.exists(keyInt);
    if (isNewPress) _keysHeldFromOs.set(keyInt, true);
    // #region agent log
    var jp = getInputByKey(key)?.justPressed ?? false;
    TutorialInputDebugLog.debugSessionLog("H1", "PreciseInputManager.onKeyDownFallback", "after_updateKeyStates", {key: keyInt, justPressed: jp, isNewPress: isNewPress, willDispatch: isNewPress});
    // #endregion agent log
    if (isNewPress)
    {
      var dir = getDirectionForKey(key);
      // #region agent log
      TutorialInputDebugLog.agentLog("H2", "PreciseInputManager.onKeyDownFallback", "dispatch to queue", {direction: dir.name});
      TutorialInputDebugLog.debugSessionLog("H2", "PreciseInputManager.onKeyDownFallback", "dispatched", {direction: dir.name});
      // #endregion agent log
      TutorialInputDebugLog.logGameAccepted(InputUtil.format(key, Device.Keys), dir);
      onInputPressed.dispatch({
        noteDirection: dir,
        timestamp: timestamp,
        keyCode: keyCode
      });
      _dirPressTimestamps.set(dir, timestamp);
    }
  }

  function onKeyUpFallback(e:KeyboardEvent):Void
  {
    var keyCode:KeyCode = cast e.keyCode;
    var key:FlxKey = convertKeyCode(keyCode);
    if (_keyList.indexOf(key) == -1) return;
    _keysHeldFromOs.remove(cast key);
    var timestamp = getCurrentTimestamp();
    updateKeyStates(key, false);
    if (getInputByKey(key)?.justReleased ?? false)
    {
      onInputReleased.dispatch({
        noteDirection: getDirectionForKey(key),
        timestamp: timestamp,
        keyCode: keyCode
      });
      _dirReleaseTimestamps.set(getDirectionForKey(key), timestamp);
    }
  }

  function handleButtonDown(gamepad:FlxGamepad, button:LimeGamepadButton, timestamp:Int64):Void
  {
    var buttonId:FlxGamepadInputID = FlxGamepadUtil.getInputID(gamepad, button);
    _debugLastRawButton = buttonId;
    _debugLastRawGamepadId = gamepad.id;
    var buttonListEntry = _buttonList.get(gamepad.id);
    _debugLastRawButtonAccepted = (buttonListEntry != null && buttonListEntry.indexOf(buttonId) != -1);
    if (buttonListEntry == null || buttonListEntry.indexOf(buttonId) == -1) return;

    // TODO: Remove this line with SDL3 when timestamps change meaning.
    // This is because SDL3's timestamps ar e measured in nanoseconds, not milliseconds.
    timestamp *= Constants.NS_PER_MS;

    updateButtonStates(gamepad, buttonId, true);

    if (getInputByButton(gamepad, buttonId)?.justPressed ?? false)
    {
      onInputPressed.dispatch({
        noteDirection: getDirectionForButton(gamepad, buttonId),
        timestamp: timestamp,
        keyCode: button // implicit cast to int
      });
      _dirPressTimestamps.set(getDirectionForButton(gamepad, buttonId), timestamp);
    }
  }

  function handleButtonUp(gamepad:FlxGamepad, button:LimeGamepadButton, timestamp:Int64):Void
  {
    var buttonId:FlxGamepadInputID = FlxGamepadUtil.getInputID(gamepad, button);

    var buttonListEntry = _buttonList.get(gamepad.id);
    if (buttonListEntry == null || buttonListEntry.indexOf(buttonId) == -1) return;

    // TODO: Remove this line with SDL3 when timestamps change meaning.
    // This is because SDL3's timestamps ar e measured in nanoseconds, not milliseconds.
    timestamp *= Constants.NS_PER_MS;

    updateButtonStates(gamepad, buttonId, false);

    if (getInputByButton(gamepad, buttonId)?.justReleased ?? false)
    {
      onInputReleased.dispatch({
        noteDirection: getDirectionForButton(gamepad, buttonId),
        timestamp: timestamp,
        keyCode: button // implicit cast to int
      });
      _dirReleaseTimestamps.set(getDirectionForButton(gamepad, buttonId), timestamp);
    }
  }

  static function convertKeyCode(input:KeyCode):FlxKey
  {
    @:privateAccess
    {
      return Keyboard.__convertKeyCode(input);
    }
  }

  /** Debug: whether the window has onKeyDownPrecise (if false, keyboard may never reach this manager). */
  public function getDebugHasPreciseKeyEvents():Bool return _debugHasPreciseKeyEvents;

  /** Debug: last key that triggered handleKeyDown (FlxKey). -1 if none. */
  public function getDebugLastRawKey():Int return _debugLastRawKey;

  /** Debug: whether that key was in the bound list (accepted). */
  public function getDebugLastRawKeyAccepted():Bool return _debugLastRawKeyAccepted;

  /** Debug: last gamepad button that triggered handleButtonDown. -1 if none. */
  public function getDebugLastRawButton():Int return _debugLastRawButton;

  /** Debug: gamepad id for that button. */
  public function getDebugLastRawGamepadId():Int return _debugLastRawGamepadId;

  /** Debug: whether that button was in the bound list (accepted). */
  public function getDebugLastRawButtonAccepted():Bool return _debugLastRawButtonAccepted;

  /** Debug: number of keys bound for note directions. */
  public function getDebugBoundKeyCount():Int return _keyList.length;

  /** Debug: copy of bound key list for display. */
  public function getDebugBoundKeys():Array<FlxKey> return _keyList.copy();

  /** Debug: copy of bound buttons for a gamepad, or empty. */
  public function getDebugBoundButtons(gamepadId:Int):Array<FlxGamepadInputID>
  {
    var entry = _buttonList.get(gamepadId);
    return entry != null ? entry.copy() : [];
  }

  function clearKeys():Void
  {
    _keyList = [];
    _keyListArray = [];
    _keyListMap.clear();
    _keyListDir.clear();
  }

  function clearButtons():Void
  {
    _buttonList = new Map();
    _buttonListMap = new Map();
    _buttonListArray = [];
    _buttonListDir.clear();

    for (gamepad in _deviceBinds.keys())
    {
      var callbacks = _deviceBinds.get(gamepad);
      var limeGamepad = FlxGamepadUtil.getLimeGamepad(gamepad);
      if (Reflect.hasField(limeGamepad, "onButtonDownPrecise"))
      {
        Reflect.field(limeGamepad, "onButtonDownPrecise").remove(callbacks.onButtonDown);
        Reflect.field(limeGamepad, "onButtonUpPrecise").remove(callbacks.onButtonUp);
      }
    }
    _deviceBinds.clear();
  }

  public override function destroy():Void
  {
    // Keyboard
    var w = FlxG.stage.application.window;
    if (_debugHasPreciseKeyEvents && Reflect.hasField(w, "onKeyDownPrecise"))
    {
      Reflect.field(w, "onKeyDownPrecise").remove(handleKeyDown);
      Reflect.field(w, "onKeyUpPrecise").remove(handleKeyUp);
    }
    else
    {
      FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyDownFallback);
      FlxG.stage.removeEventListener(KeyboardEvent.KEY_UP, onKeyUpFallback);
    }

    clearKeys();
    clearButtons();
  }
}

class PreciseInputList extends FlxKeyList
{
  var _preciseInputManager:PreciseInputManager;

  public function new(state:FlxInputState, preciseInputManager:FlxKeyManager<Dynamic, Dynamic>)
  {
    super(state, preciseInputManager);

    _preciseInputManager = cast preciseInputManager;
  }

  static function getKeysForDir(noteDir:NoteDirection):Array<FlxKey>
  {
    return PreciseInputManager.getKeysForDirection(PlayerSettings.player1.controls, noteDir);
  }

  function isKeyValid(key:FlxKey):Bool
  {
    @:privateAccess
    {
      return _preciseInputManager._keyListMap.exists(key);
    }
  }

  public function checkFlxKey(key:FlxKey):Bool
  {
    if (isKeyValid(key)) return check(cast key);
    return false;
  }

  public function checkDir(noteDir:NoteDirection):Bool
  {
    for (key in getKeysForDir(noteDir))
    {
      if (check(_preciseInputManager.getInputByKey(key)?.ID)) return true;
    }
    return false;
  }

  public var NOTE_LEFT(get, never):Bool;

  function get_NOTE_LEFT():Bool return checkDir(NoteDirection.LEFT);

  public var NOTE_DOWN(get, never):Bool;

  function get_NOTE_DOWN():Bool return checkDir(NoteDirection.DOWN);

  public var NOTE_UP(get, never):Bool;

  function get_NOTE_UP():Bool return checkDir(NoteDirection.UP);

  public var NOTE_RIGHT(get, never):Bool;

  function get_NOTE_RIGHT():Bool return checkDir(NoteDirection.RIGHT);
}

typedef PreciseInputEvent =
{
  /**
   * The direction of the input.
   */
  noteDirection:NoteDirection,

  /**
   * The timestamp of the input. Measured in nanoseconds.
   */
  timestamp:Int64,

  /**
   * The key that was used for the input.
   * Used to distinguish between multiple inputs for the same direction.
   */
  keyCode:Int
};
