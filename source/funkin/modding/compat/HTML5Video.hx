package funkin.modding.compat;

#if html5
import funkin.graphics.video.FlxVideo;
import lime.app.Event;
import openfl.display.BitmapData;
import openfl.events.NetStatusEvent;

/**
 * Reimplements the interface for desktop video playback using an HTML5 video.
 */
class HTML5Video extends FlxVideo
{
  /**
   * Dummy class to simulate the interface of FlxInternalVideo.
   */
  public var bitmap(default, null):DummyFlxInternalVideo;

  var endEventSent:Bool = false;
  var stopEventSent:Bool = false;

  public function new(x:Float = 0, y:Float = 0)
  {
    super();
    this.x = x;
    this.y = y;
    bitmap = new DummyFlxInternalVideo(this);
  }

  override public function load(?videoPath:Dynamic, ?options:Array<String>):Bool
  {
    endEventSent = false;
    stopEventSent = false;
    final loaded:Bool = super.load(videoPath, options);
    if (loaded)
    {
      bitmap.onOpening.dispatch();
    }
    else
    {
      bitmap.onEncounteredError.dispatch('Video asset not found or could not be loaded: ' + Std.string(videoPath));
    }
    return loaded;
  }

  override function onVideoReady():Void
  {
    super.onVideoReady();
    if (!videoAvailable) return;

    bitmap.onFormatSetup.dispatch();
    bitmap.onVideoFormatSetup.dispatch();
  }

  override function onNetStreamStatus(event:NetStatusEvent):Void
  {
    switch (event.info.code)
    {
      case 'NetStream.Play.Start' | 'NetStream.Unpause.Notify':
        if (!isPaused)
        {
          endEventSent = false;
          stopEventSent = false;
          bitmap.onPlaying.dispatch();
        }
      case 'NetStream.Pause.Notify':
        if (isPaused) bitmap.onPaused.dispatch();
      case 'NetStream.Play.Stop':
        dispatchStopped();
      case 'NetStream.Play.Complete':
        if (!endEventSent)
        {
          endEventSent = true;
          bitmap.onEndReached.dispatch();
        }
        dispatchStopped();
        super.onNetStreamStatus(event);
      case 'NetStream.Play.StreamNotFound' | 'NetStream.Play.Failed' | 'NetStream.Play.FileStructureInvalid' | 'NetStream.Play.NoSupportedTrackFound':
        bitmap.onEncounteredError.dispatch(event.info.code);
      default:
        super.onNetStreamStatus(event);
    }
  }

  public function precache(videoPath:Dynamic, ?options:Array<String>):Bool
  {
    return load(videoPath, options);
  }

  override public function stop():Void
  {
    super.stop();
    dispatchStopped();
  }

  function dispatchStopped():Void
  {
    if (stopEventSent) return;
    stopEventSent = true;
    bitmap.onStopped.dispatch();
  }

  public function loadFromSubItem(index:Int, ?options:Array<String>):Bool
  {
    return false;
  }

  public function parseWithOptions(parseFlag:Int, timeout:Int):Bool
  {
    return false;
  }

  public function parseStop():Void
  {
  }

  public function addSlave(type:Int, location:String, select:Bool):Bool
  {
    return false;
  }

  override public function kill():Void
  {
    pause();
    super.kill();
  }

  override public function revive():Void
  {
    super.revive();
    resume();
  }
}

/**
 * Dummy class to simulate the interface of FlxInternalVideo.
 */
class DummyFlxInternalVideo
{
  final owner:HTML5Video;

  public var bitmapData(get, never):Null<BitmapData>;
  public var time(get, set):Float;
  public var rate(get, set):Float;
  public var volume(get, set):Float;
  public var isPlaying(get, never):Bool;
  public var onOpening(default, null):Event<Void->Void> = new Event<Void->Void>();
  public var onPlaying(default, null):Event<Void->Void> = new Event<Void->Void>();
  public var onStopped(default, null):Event<Void->Void> = new Event<Void->Void>();
  public var onPaused(default, null):Event<Void->Void> = new Event<Void->Void>();
  public var onEndReached(default, null):Event<Void->Void> = new Event<Void->Void>();
  public var onEncounteredError(default, null):Event<String->Void> = new Event<String->Void>();
  public var onFormatSetup(default, null):Event<Void->Void> = new Event<Void->Void>();
  public var onVideoFormatSetup(default, null):Event<Void->Void> = new Event<Void->Void>();

  public function new(owner:HTML5Video)
  {
    this.owner = owner;
  }

  function get_bitmapData():Null<BitmapData>
  {
    return owner.pixels;
  }

  function get_time():Float
  {
    return owner.currentTime;
  }

  function set_time(value:Float):Float
  {
    return owner.currentTime = value;
  }

  function get_rate():Float
  {
    return owner.rate;
  }

  function set_rate(value:Float):Float
  {
    return owner.rate = value;
  }

  function get_volume():Float
  {
    return owner.volume;
  }

  function set_volume(value:Float):Float
  {
    return owner.volume = value;
  }

  function get_isPlaying():Bool
  {
    return !owner.isPaused;
  }
}
#end
