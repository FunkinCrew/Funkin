package funkin.audio.filters;

import funkin.util.AudioDSPUtil;
import lime.media.filters.bridge.BridgeFilterProcessor;
import lime.utils.Float32Array;

class RadioFilterProcessor extends BridgeFilterProcessor
{
  public var drive:Float;

  public function new(drive:Float = 3):Void
  {
    super();

    this.drive = drive;
  }

  public override function process(frames:Float32Array, frameCount:Int, channels:Int, sampleRate:Int):Void
  {
    AudioDSPUtil.drive(frames, frameCount * channels, drive);
  }
}
