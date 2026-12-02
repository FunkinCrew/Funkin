package funkin.audio.filters;

import funkin.util.DSPUtil;
import lime.media.filters.bridge.BridgeFilterProcessor;
import lime.utils.Float32Array;

/**
 * The bridged filter processor for the RadioFilter.
**/
class RadioFilterProcessor extends BridgeFilterProcessor
{
  public var drive:Float;

  public function new(drive:Float = 3):Void
  {
    super();

    this.drive = drive;
  }

  override public function process(frames:Float32Array, frameCount:Int, channels:Int, sampleRate:Int):Void
  {
    DSPUtil.drive(frames, frameCount * channels, drive);
  }
}
