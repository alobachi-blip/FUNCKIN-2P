package funkin.util;

import funkin.play.notes.NoteDirection;
import haxe.Json;
import haxe.io.Path;
#if sys
import sys.io.File;
#end

/**
 * When debug server is attached, traces keyboard input in Tutorial mode
 * so you can compare OS-level events vs what the game received/accepted.
 * Output appears in the IDE Debug Console.
 */
class TutorialInputDebugLog
{
  public static var enabled:Bool = false;

  // #region agent log
  #if sys
  public static function agentLog(hypothesisId:String, location:String, message:String, data:Dynamic):Void
  {
    try
    {
      var payload = {
        sessionId: "3303b4",
        runId: "run1",
        hypothesisId: hypothesisId,
        location: location,
        message: message,
        data: data,
        timestamp: Std.int(Date.now().getTime())
      };
      var path = "debug-3303b4.log";
      var f = File.append(path, false);
      f.writeString(Json.stringify(payload) + "\n");
      f.close();
    }
    catch (_:Dynamic) {}
  }

  /** Debug session: write NDJSON to debug-f20087.log next to the running exe (session f20087). */
  public static function debugSessionLog(hypothesisId:String, location:String, message:String, data:Dynamic):Void
  {
    try
    {
      var payload = {
        sessionId: "f20087",
        runId: "run1",
        hypothesisId: hypothesisId,
        location: location,
        message: message,
        data: data,
        timestamp: Std.int(Date.now().getTime())
      };
      var logPath = getDebugSessionLogPath();
      trace('[AgentLog] write ' + logPath + ' ' + hypothesisId + ' ' + location + ' ' + message);
      var f = File.append(logPath, false);
      f.writeString(Json.stringify(payload) + "\n");
      f.close();
    }
    catch (e:Dynamic)
    {
      trace('[AgentLog] FAILED write debug session log: ' + Std.string(e));
    }
  }

  /** Log path next to the running exe so manual launch and lime test write to the same file. */
  static function getDebugSessionLogPath():String
  {
    try
    {
      // Always write to the workspace root for this debug session.
      // This keeps the log path stable regardless of how the game is launched.
      return "d:/Funkin/debug-f20087.log";
    }
    catch (_:Dynamic) {}
    return "debug-f20087.log";
  }
  #else
  public static inline function agentLog(hypothesisId:String, location:String, message:String, data:Dynamic):Void {}
  public static inline function debugSessionLog(hypothesisId:String, location:String, message:String, data:Dynamic):Void {}
  #end
  // #endregion agent log

  /** Call when OS delivers a key event (before game accepts/rejects). */
  public static function logOsKey(keyCode:Int, keyName:String, acceptedByGame:Bool):Void
  {
    if (!enabled) return;
    #if debug
    trace('[TutorialInput] OS keyCode=$keyCode key=$keyName acceptedByGame=$acceptedByGame');
    #end
  }

  /** Call when the game accepts the key and dispatches to PlayState queue. */
  public static function logGameAccepted(keyName:String, direction:NoteDirection):Void
  {
    if (!enabled) return;
    #if debug
    trace('[TutorialInput] GAME_ACCEPTED key=$keyName direction=${direction.name}');
    #end
  }

  /** Call when PlayState processes the input from the queue (hit note or ghost). */
  public static function logGameProcessed(direction:NoteDirection, hitNote:Bool):Void
  {
    if (!enabled) return;
    #if debug
    trace('[TutorialInput] GAME_PROCESSED direction=${direction.name} hitNote=$hitNote');
    #end
  }
}
