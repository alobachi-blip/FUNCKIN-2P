package funkin.util;

#if (windows && cpp && sys)
/**
 * Minimal Windows OS-level keyboard injection for automated tests.
 * Uses SendInput to synthesize key down/up events.
 */
@:nullSafety
@:cppInclude("windows.h")
class WinInput
{
  public static function keyDown(vk:Int):Int
  {
    return send(vk, false);
  }

  public static function keyUp(vk:Int):Int
  {
    return send(vk, true);
  }

  public static function getForegroundWindowHandle():Float
  {
    // Return as Float so it can hold pointer-sized values safely in Haxe on 64-bit.
    return untyped __cpp__('(double)(intptr_t)::GetForegroundWindow();');
  }

  public static function getForegroundWindowProcessId():Int
  {
    return untyped __cpp__('([]()->int{
      DWORD pid = 0;
      HWND hwnd = ::GetForegroundWindow();
      if (hwnd) ::GetWindowThreadProcessId(hwnd, &pid);
      return (int)pid;
    })()');
  }

  public static function getCurrentProcessId():Int
  {
    return untyped __cpp__('(int)::GetCurrentProcessId();');
  }

  public static function getLastErrorCode():Int
  {
    return untyped __cpp__('(int)::GetLastError();');
  }

  static inline function send(vk:Int, isUp:Bool):Int
  {
    return untyped __cpp__('([&]()->int{
      int _vk = (int){0};
      bool _up = (bool){1};
      ::SetLastError(0);
      INPUT ip;
      ::ZeroMemory(&ip, sizeof(INPUT));
      ip.type = INPUT_KEYBOARD;
      ip.ki.wVk = (WORD)_vk;
      ip.ki.wScan = 0;
      DWORD flags = (DWORD)(_up ? KEYEVENTF_KEYUP : 0);
      // Arrow keys and adjacent navigation keys are "extended" on Windows; omitting this often breaks SendInput → app key routing.
      switch (_vk) {
        case 0x21: case 0x22: case 0x23: case 0x24: case 0x25: case 0x26: case 0x27: case 0x28:
        case 0x2D: case 0x2E:
          flags |= KEYEVENTF_EXTENDEDKEY;
          break;
        default:
          break;
      }
      ip.ki.dwFlags = flags;
      ip.ki.time = 0;
      ip.ki.dwExtraInfo = 0;
      UINT sent = ::SendInput(1, &ip, sizeof(INPUT));
      return (int)sent;
    })()', vk, isUp);
  }
}
#else
@:nullSafety
class WinInput
{
  public static function keyDown(vk:Int):Int return 0;
  public static function keyUp(vk:Int):Int return 0;
  public static function getForegroundWindowHandle():Float return 0;
  public static function getForegroundWindowProcessId():Int return 0;
  public static function getCurrentProcessId():Int return 0;
  public static function getLastErrorCode():Int return 0;
}
#end

