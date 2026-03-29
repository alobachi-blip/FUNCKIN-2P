package funkin.ui.story;

import flixel.FlxG;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.audio.FunkinSound;
import funkin.ui.MusicBeatSubState;
import funkin.util.logging.VersusFlowLog;
import funkin.Paths;

/**
 * Shown after opponent type is chosen in Versus mode.
 * Currently a placeholder — both players use the song's default characters.
 * Future: implement actual character selection per player.
 */
class VersusCharacterSelectSubState extends MusicBeatSubState
{
  var onConfirm:() -> Void;
  var onBack:() -> Void;

  public function new(onConfirm:() -> Void, onBack:() -> Void)
  {
    super(0x80000000);
    this.onConfirm = onConfirm;
    this.onBack = onBack;
  }

  override function create():Void
  {
    super.create();

    var title = new FlxText(0, 80, 0, "Characters", 28);
    title.screenCenter(X);
    title.setFormat(Paths.font("vcr.ttf"), 28, FlxColor.WHITE, CENTER);
    add(title);

    var text1P = new FlxText(0, 200, 0, "1P: (song default)", 24);
    text1P.screenCenter(X);
    text1P.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.YELLOW, CENTER);
    add(text1P);

    var text2P = new FlxText(0, 260, 0, "2P: (song default)", 24);
    text2P.screenCenter(X);
    text2P.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.CYAN, CENTER);
    add(text2P);

    var hint = new FlxText(0, 370, 0, "ENTER to start  |  ESC to go back", 18);
    hint.screenCenter(X);
    hint.setFormat(Paths.font("vcr.ttf"), 18, FlxColor.fromRGB(180, 180, 180), CENTER);
    add(hint);
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (controls.ACCEPT_P)
    {
      FunkinSound.playOnce(Paths.sound('confirmMenu'));
      VersusFlowLog.log("versus_character_placeholder_confirm", { note: "default_song_characters" });
      onConfirm();
      close();
    }
    if (controls.BACK_P)
    {
      FunkinSound.playOnce(Paths.sound('cancelMenu'));
      VersusFlowLog.log("versus_character_placeholder_cancelled", {});
      onBack();
      close();
    }
  }
}
