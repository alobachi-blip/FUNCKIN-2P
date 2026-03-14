package funkin.util;

import funkin.play.notes.NoteDirection;

/**
 * When debug server is attached, traces keyboard input in Tutorial mode
 * so you can compare OS-level events vs what the game received/accepted.
 * Output appears in the IDE Debug Console.
 */
class TutorialInputDebugLog
{
  public static var enabled:Bool = false;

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
