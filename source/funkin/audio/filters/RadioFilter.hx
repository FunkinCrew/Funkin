package funkin.audio.filters;

import lime.media.filters.ChainFilter;
import lime.media.filters.HighPassFilter;
import lime.media.filters.LowPassFilter;
import lime.media.filters.bridge.BridgeFilter;

/**
 * Makes a sound like it's coming through a cheap radio or walkie-talkie.
 * Made this as a basic example of a double-node filter. - MOoons
 * Usage:
 * ```haxe
 * var radio = new RadioFilter();
 * FlxG.sound.music.addFilter(radio);
 * radio.drive = 5; // mmmmmm.. crunch.
 * radio.setBand(500, 2500); // narrower, tinnier
 * ```
 */
class RadioFilter extends ChainFilter
{
  /**
   * Crunchy value
   */
  public var drive(get, set):Float;

  var highPass:HighPassFilter;
  var driveProcessor:RadioFilterProcessor;
  var driveFilter:BridgeFilter;
  var lowPass:LowPassFilter;

  /**
   * Creates a new RadioFilter
   * @param lowCutHz Everything below this is cut, as if put through a small speaker.
   * @param highCutHz Everything above this is cut and narrowed.
   * @param drive How much distortion to add.
   */
  public function new(lowCutHz:Float = 400, highCutHz:Float = 3000, drive:Float = 3)
  {
    super();

    highPass = new HighPassFilter(lowCutHz, 2);

    driveProcessor = new RadioFilterProcessor(drive);

    driveFilter = new BridgeFilter(driveProcessor); // poop

    lowPass = new LowPassFilter(highCutHz, 2);

    add(highPass);
    add(driveFilter);
    add(lowPass);
  }

  /**
   * Changes which frequencies get through
   * @param lowCutHz The low cuts to pass through highpass
   * @param highCutHz The high cuts to pass through lowpass
   */
  public function setBand(lowCutHz:Float, highCutHz:Float):Void
  {
    highPass.cutoffFrequency = lowCutHz;
    highPass.reinit();

    lowPass.cutoffFrequency = highCutHz;
    lowPass.reinit();
  }

  /**
   * Releases all three filters.
   */
  override public function dispose():Void
  {
    super.dispose();

    highPass = null;
    driveFilter = null;
    lowPass = null;
  }

  function get_drive():Float
  {
    return driveProcessor.drive;
  }

  function set_drive(value:Float):Float
  {
    return driveProcessor.drive = Math.max(0.01, value);
  }
}
