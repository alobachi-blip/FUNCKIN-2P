package funkin.ui.story;

import flixel.FlxG;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.audio.FunkinSound;
import funkin.ui.MusicBeatSubState;
import funkin.Paths;

/**
 * Shown after selecting the Versus level in Story Mode.
 * Lets the player choose between VS CPU (bot plays opponent) or VS 2P (second human).
 *
 * ESC correctly cancels and returns to Story Menu via the onBack callback,
 * resetting selectedLevel so the player can pick again.
 */
class VersusOpponentSelectSubState extends MusicBeatSubState
{
  var options:Array<FlxText> = [];
  var selectedIndex:Int = 0;
  var onSelect:(versus2p:Bool) -> Void;
  var onBack:() -> Void;

  public function new(onSelect:(versus2p:Bool) -> Void, onBack:() -> Void)
  {
    super(0x80000000);
    this.onSelect = onSelect;
    this.onBack = onBack;
  }

  override function create():Void
  {
    super.create();

    var title = new FlxText(0, 80, 0, "Choose opponent", 28);
    title.screenCenter(X);
    title.setFormat(Paths.font("vcr.ttf"), 28, FlxColor.WHITE, CENTER);
    add(title);

    var optCpu = new FlxText(0, 220, FlxG.width - 80, "VS CPU", 24);
    optCpu.screenCenter(X);
    optCpu.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.WHITE, CENTER);
    add(optCpu);
    options.push(optCpu);

    var opt2p = new FlxText(0, 280, FlxG.width - 80, "VS 2P", 24);
    opt2p.screenCenter(X);
    opt2p.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.WHITE, CENTER);
    add(opt2p);
    options.push(opt2p);

    updateHighlight();
  }

  function updateHighlight():Void
  {
    for (i in 0...options.length)
      options[i].color = (i == selectedIndex) ? FlxColor.YELLOW : FlxColor.WHITE;
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (controls.UI_UP_P)
    {
      selectedIndex = selectedIndex <= 0 ? options.length - 1 : selectedIndex - 1;
      FunkinSound.playOnce(Paths.sound('scrollMenu'), 0.4);
      updateHighlight();
    }
    if (controls.UI_DOWN_P)
    {
      selectedIndex = (selectedIndex + 1) % options.length;
      FunkinSound.playOnce(Paths.sound('scrollMenu'), 0.4);
      updateHighlight();
    }
    if (controls.ACCEPT_P)
    {
      FunkinSound.playOnce(Paths.sound('confirmMenu'));
      onSelect(selectedIndex == 1);
      close();
    }
    if (controls.BACK_P)
    {
      FunkinSound.playOnce(Paths.sound('cancelMenu'));
      onBack();
      close();
    }
  }
}
