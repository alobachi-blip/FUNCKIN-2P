package funkin.util.logging;

import funkin.util.DateUtil;
import funkin.util.FileUtil;
import haxe.Json;

#if sys
import sys.io.File;
#end

/**
 * Append-only NDJSON log for tracing Versus campaign flow and whether two-human input is active.
 * Path: `logs/versus-flow.log` (relative to process working directory, usually project root or export bin).
 */
@:nullSafety
class VersusFlowLog
{
  public static final FILE_NAME:String = "versus-flow.log";

  /**
   * @param event Short machine-readable event id (e.g. `story_confirm_level`).
   * @param data Serializable fields only (strings, bools, numbers).
   */
  public static function log(event:String, ?data:Dynamic):Void
  {
    #if sys
    try
    {
      FileUtil.createDirIfNotExists(CrashHandler.LOG_FOLDER);
      var path = CrashHandler.LOG_FOLDER + "/" + FILE_NAME;
      var payload:Dynamic = {
        ts: DateUtil.generateTimestamp(),
        event: event,
        data: data != null ? data : {}
      };
      var f = File.append(path, false);
      f.writeString(Json.stringify(payload) + "\n");
      f.close();
      trace('[VersusFlow] ' + event + ' ' + Json.stringify(data != null ? data : {}));
    }
    catch (e:Dynamic)
    {
      trace('[VersusFlow] write failed: ' + Std.string(e));
    }
    #else
    trace('[VersusFlow] ' + event);
    #end
  }
}
