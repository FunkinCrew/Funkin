package funkin.graphics.video;

#if html5
import flixel.FlxG;
import funkin.assets.Assets;
import funkin.assets.Paths;
import funkin.assets.Paths.AssetPath;
import funkin.audio.FunkinSound;
import funkin.graphics.FunkinSprite;
import haxe.io.Path;
import js.html.Blob;
import js.html.URL;
import openfl.events.NetStatusEvent;
import openfl.media.SoundTransform;
import openfl.media.Video;
import openfl.net.NetConnection;
import openfl.net.NetStream;

/**
 * Plays a video via a NetStream. Only works on HTML5.
 * This does NOT replace hxvlc, nor does hxvlc replace this.
 * hxvlc only works on native and does not work on HTML5!
 */
@:nullSafety
@:access(openfl.media.Video)
class FlxVideo extends FunkinSprite
{
  var video:Video;
  var netConnection:NetConnection;
  var netStream:NetStream;
  var videoUrl:Null<String> = null;
  var volumeListenerAdded:Bool = false;

  /**
   * A callback to execute when the video finishes.
   */
  public var finishCallback:Null<Void->Void> = null;

  public var isLoaded(default, null):Bool = false;
  public var isPaused(default, null):Bool = true;
  public var videoAvailable(default, null):Bool = false;
  public var currentTime(get, set):Float;
  public var rate(get, set):Float;
  public var volume(get, set):Float;

  var playbackRate:Float = 1;
  var playbackVolume:Float = 1;

  @:nullSafety(Off)
  public function new(?videoPath:Dynamic)
  {
    super();

    video = new Video();
    video.x = 0;
    video.y = 0;
    video.alpha = 0;

    netConnection = new NetConnection();
    netConnection.connect(null);
    netStream = new NetStream(netConnection);
    netStream.addEventListener(NetStatusEvent.NET_STATUS, onNetStreamStatus);
    netStream.client = {
      onMetaData: onClientMetaData
    };
    video.attachNetStream(netStream);

    if (videoPath != null && load(videoPath)) resumeVideo();
  }

  public function load(?videoPath:Dynamic, ?options:Array<String>):Bool
  {
    if (videoPath == null) return false;

    final rawPath:String = Std.string(videoPath);
    if (StringTools.startsWith(rawPath, 'http://') || StringTools.startsWith(rawPath, 'https://') || StringTools.startsWith(rawPath, 'blob:'))
    {
      startStream(rawPath, false);
      return true;
    }

    return loadAsset(resolveAssetPath(rawPath), options);
  }

  public function loadAsset(assetPath:AssetPath, ?options:Array<String>):Bool
  {
    if (assetPath == null) return false;

    final bytes = Assets.getBytes(assetPath);
    final blob = new Blob([bytes.getData()], {
      type: getMimeType(assetPath.ext)
    });
    startStream(URL.createObjectURL(blob), true);
    return true;
  }

  function startStream(source:String, ownsUrl:Bool):Void
  {
    isLoaded = true;
    isPaused = true;
    videoAvailable = false;

    if (!FlxG.game.contains(video)) FlxG.game.addChild(video);

    netStream.soundTransform = new SoundTransform(0);
    netStream.play(source);
    netStream.pause();

    if (videoUrl != null) URL.revokeObjectURL(videoUrl);
    videoUrl = ownsUrl ? source : null;
  }

  static function resolveAssetPath(path:String):AssetPath
  {
    var rawPath:String = path;
    var library:String = 'default';
    final separator:Int = rawPath.indexOf(':');
    if (separator > 0)
    {
      library = rawPath.substring(0, separator);
      rawPath = rawPath.substring(separator + 1);
    }

    final extension:String = Path.extension(rawPath);
    final filePath:String = extension == '' ? rawPath : Path.withoutExtension(rawPath);
    return Paths.file(filePath, extension == '' ? 'mp4' : extension, false, library);
  }

  static function getMimeType(extension:String):String
  {
    return switch (extension.toLowerCase())
    {
      case 'webm':
        'video/webm';
      case 'mkv':
        'video/x-matroska';
      case 'mov':
        'video/quicktime';
      case 'ogv':
        'video/ogg';
      case 'avi':
        'video/x-msvideo';
      case 'mpg' | 'mpeg':
        'video/mpeg';
      case '3gp':
        'video/3gpp';
      case 'm4v':
        'video/mp4';
      default:
        'video/mp4';
    }
  }

  public function play():Bool
  {
    if (!isLoaded) return false;
    resumeVideo();
    return true;
  }

  public function pause():Void
  {
    pauseVideo();
  }

  public function resume():Void
  {
    resumeVideo();
  }

  public function stop():Void
  {
    pauseVideo();
    restartVideo();
  }

  public function togglePaused():Void
  {
    if (isPaused) resumeVideo();
    else
      pauseVideo();
  }

  public function pauseVideo():Void
  {
    if (!isLoaded || isPaused) return;
    isPaused = true;
    netStream.pause();
  }

  public function resumeVideo():Void
  {
    if (!isLoaded || !isPaused) return;
    if (!FlxG.game.contains(video)) FlxG.game.addChild(video);
    isPaused = false;
    netStream.resume();
  }

  public function restartVideo():Void
  {
    if (isLoaded) netStream.seek(0);
  }

  public function finishVideo():Void
  {
    pauseVideo();
    if (FlxG.game.contains(video)) FlxG.game.removeChild(video);
    if (finishCallback != null) finishCallback();
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (videoAvailable && FlxG.stage != null && FlxG.stage.context3D != null)
    {
      video.__getTexture(FlxG.stage.context3D);
    }
  }

  public var time(get, set):Float;

  function get_time():Float
  {
    return netStream.time * 1000;
  }

  function set_time(value:Float):Float
  {
    if (isLoaded) netStream.seek(Math.max(0, value / 1000));
    return value;
  }

  function get_currentTime():Float
  {
    return time;
  }

  function set_currentTime(value:Float):Float
  {
    return set_time(value);
  }

  function get_rate():Float
  {
    return playbackRate;
  }

  function set_rate(value:Float):Float
  {
    playbackRate = value;
    return value;
  }

  function get_volume():Float
  {
    return playbackVolume;
  }

  function set_volume(value:Float):Float
  {
    playbackVolume = value;
    netStream.soundTransform = new SoundTransform(value);
    return value;
  }

  public function onClientMetaData(metaData:Dynamic):Void
  {
    onVideoReady();
  }

  function onVideoReady():Void
  {
    final videoWidth:Int = video.videoWidth;
    final videoHeight:Int = video.videoHeight;
    if (videoWidth <= 0 || videoHeight <= 0) return;

    video.width = videoWidth;
    video.height = videoHeight;
    video.smoothing = antialiasing;

    final context = FlxG.stage == null ? null : FlxG.stage.context3D;
    if (context == null) return;

    final texture = video.__getTexture(context);
    if (texture == null) return;

    if (loadTextureBase(texture) == null) return;

    setGraphicSize(FlxG.width, FlxG.height);
    updateHitbox();
    videoAvailable = true;

    if (!volumeListenerAdded)
    {
      FunkinSound.onVolumeChanged.add(onVolumeChanged);
      volumeListenerAdded = true;
    }
    onVolumeChanged(FlxG.sound.muted ? 0 : FlxG.sound.volume);
  }

  function onVolumeChanged(value:Float):Void
  {
    playbackVolume = value;
    netStream.soundTransform = new SoundTransform(value);
  }

  function onNetStreamStatus(event:NetStatusEvent):Void
  {
    if (event.info.code == 'NetStream.Play.Complete') finishVideo();
  }

  override public function destroy():Void
  {
    if (volumeListenerAdded) FunkinSound.onVolumeChanged.remove(onVolumeChanged);
    netStream.removeEventListener(NetStatusEvent.NET_STATUS, onNetStreamStatus);
    netStream.dispose();

    if (FlxG.game.contains(video)) FlxG.game.removeChild(video);
    if (videoUrl != null) URL.revokeObjectURL(videoUrl);
    videoUrl = null;

    super.destroy();
  }
}
#end
