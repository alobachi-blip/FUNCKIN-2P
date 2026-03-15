package funkin.util;

import funkin.play.notes.NoteDirection;
import haxe.Json;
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
  #if (sys && debug)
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

  /** Debug session: write NDJSON to debug-f20087.log (session f20087). */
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
      var f = File.append("debug-f20087.log", false);
      f.writeString(Json.stringify(payload) + "\n");
      f.close();
    }
    catch (_:Dynamic) {}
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
