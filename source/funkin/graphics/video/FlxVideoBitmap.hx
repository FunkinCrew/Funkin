package funkin.graphics.video;

#if html5
import lime.app.Event;
import openfl.display.BitmapData;

/**
 * Reimplements the interface for desktop video playback using an HTML5 video.
 */
@:nullSafety
@:access(funkin.graphics.video.FlxVideo)
class FlxVideoBitmap
{
  final owner:FlxVideo;

  public var bitmapData(get, never):Null<BitmapData>;
  public var time(get, set):Float;
  public var length(get, never):Float;
  public var position(get, set):Float;
  public var rate(get, set):Float;
  public var volume(get, set):Float;
  public var isPlaying(get, never):Bool;
  public var isSeekable(get, never):Bool;
  public var smoothing(default, set):Bool = true;
  public var onOpening(default, null):Event<Void->Void> = new Event<Void->Void>();
  public var onPlaying(default, null):Event<Void->Void> = new Event<Void->Void>();
  public var onStopped(default, null):Event<Void->Void> = new Event<Void->Void>();
  public var onPaused(default, null):Event<Void->Void> = new Event<Void->Void>();
  public var onEndReached(default, null):Event<Void->Void> = new Event<Void->Void>();
  public var onEncounteredError(default, null):Event<String->Void> = new Event<String->Void>();
  public var onFormatSetup(default, null):Event<Void->Void> = new Event<Void->Void>();
  public var onVideoFormatSetup(default, null):Event<Void->Void> = new Event<Void->Void>();
  public var onTimeChanged(default, null):Event<Float->Void> = new Event<Float->Void>();
  public var onLengthChanged(default, null):Event<Float->Void> = new Event<Float->Void>();
  public var onPositionChanged(default, null):Event<Float->Void> = new Event<Float->Void>();

  public function new(owner:FlxVideo)
  {
    this.owner = owner;
  }

  function get_bitmapData():Null<BitmapData>
  {
    return owner.frameBitmap;
  }

  function get_time():Float
  {
    return owner.videoElement.currentTime * 1000;
  }

  function set_time(value:Float):Float
  {
    if (owner.videoElement.readyState >= 1 && owner.videoElement.seekable.length > 0)
    {
      owner.videoElement.currentTime = Math.max(0, value / 1000);
    }

    return value;
  }

  function get_length():Float
  {
    final duration:Float = owner.videoElement.duration;
    return Math.isNaN(duration) ? 0 : duration * 1000;
  }

  function get_position():Float
  {
    final totalLength:Float = length;
    return totalLength <= 0 ? 0 : time / totalLength;
  }

  function set_position(value:Float):Float
  {
    final bounded:Float = Math.max(0, Math.min(1, value));
    if (length > 0) time = length * bounded;
    return value;
  }

  function get_rate():Float
  {
    return owner.videoElement.playbackRate;
  }

  function set_rate(value:Float):Float
  {
    return owner.setPlaybackRate(value);
  }

  function get_volume():Float
  {
    return owner.videoElement.volume;
  }

  function set_volume(value:Float):Float
  {
    return owner.setPlaybackVolume(value);
  }

  function get_isPlaying():Bool
  {
    return !owner.videoElement.paused && !owner.videoElement.ended;
  }

  function get_isSeekable():Bool
  {
    return owner.videoElement.seekable != null && owner.videoElement.seekable.length > 0;
  }

  function set_smoothing(value:Bool):Bool
  {
    smoothing = value;
    owner.setVideoSmoothing(value);
    return value;
  }
}
#end
