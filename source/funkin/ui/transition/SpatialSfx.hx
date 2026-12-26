package funkin.ui.transition;

import flixel.FlxG;
import flixel.math.FlxMath;
import funkin.assets.Paths.AssetPath;
import lime.media.filters.HighShelfFilter;
import lime.media.filters.LowPassFilter;
import funkin.audio.FunkinSound;

// please domsone do the docs i cant rn dude im too tired.

class SpatialSfx
{
  static inline final SOUND_COUNT:Int = 12;
  static var stickerSounds:Array<SpatialSticker> = [];
  static var nextSound:Int = 0;

  public static function playAt(path:AssetPath, x:Float, y:Float, volume:Float = 1.0):Void
  {
    if (stickerSounds.length == 0)
    {
      for (i in 0...SOUND_COUNT) stickerSounds.push(new SpatialSticker());
    }

    var snd:SpatialSticker = stickerSounds[nextSound];
    nextSound = (nextSound + 1) % SOUND_COUNT;

    snd.play(path, x, y, volume);
  }

  public static function dispose():Void
  {
    for (snd in stickerSounds) snd.dispose();

    stickerSounds = [];
    nextSound = 0;
  }
}

class SpatialSticker
{
  static inline final MAX_PAN:Float = 0.95;
  static inline final TOP_SHELF_DB:Float = 6; // 3
  static inline final BOTTOM_SHELF_DB:Float = -16; // -8
  static inline final SHELF_FREQUENCY:Float = 3000;
  static inline final CENTER_CUTOFF:Float = 20000;
  static inline final CORNER_CUTOFF:Float = 8000;
  static inline final CORNER_VOLUME:Float = 0.7;

  var sound:FunkinSound;
  var shelf:HighShelfFilter;
  var lowPass:LowPassFilter;

  public function new()
  {
    sound = new FunkinSound();

    sound.persist = true;

    shelf = new HighShelfFilter(SHELF_FREQUENCY, 0, 1);
    lowPass = new LowPassFilter(CENTER_CUTOFF, 1);
  }

  public function play(path:AssetPath, x:Float, y:Float, volume:Float):Void
  {
    var nx:Float = FlxMath.bound(x / FlxG.width * 2 - 1, -1, 1);
    var ny:Float = FlxMath.bound(y / FlxG.height * 2 - 1, -1, 1);

    var dist:Float = Math.min(1, Math.sqrt(nx * nx + ny * ny) / Math.sqrt(2));

    sound.removeFilter(shelf);
    sound.removeFilter(lowPass);
    sound.stop();

    shelf.gainDB = ny < 0 ? -ny * TOP_SHELF_DB : ny * BOTTOM_SHELF_DB;
    shelf.reinit();

    lowPass.cutoffFrequency = CENTER_CUTOFF - (CENTER_CUTOFF - CORNER_CUTOFF) * dist * dist;
    lowPass.reinit();

    sound.loadAudio(path.toString(), false, false);
    sound.volume = volume * FlxMath.lerp(1, CORNER_VOLUME, dist);
    sound.pan = nx * MAX_PAN;

    sound.addFilter(shelf);
    sound.addFilter(lowPass);

    sound.play(true);
  }

  public function dispose():Void
  {
    sound.stop();
    sound.removeFilter(shelf);
    sound.removeFilter(lowPass);

    shelf.dispose();
    lowPass.dispose();

    sound.persist = false;
    sound.destroy();
  }
}
