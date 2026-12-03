package funkin.graphics.video;

#if html5
import flixel.FlxG;
import flixel.util.FlxColor;
import funkin.assets.Assets;
import funkin.assets.FunkinAssetCache;
import funkin.assets.Paths;
import funkin.assets.Paths.AssetPath;
import funkin.audio.FunkinSound;
import funkin.graphics.FunkinSprite;
import funkin.play.PlayState;
import haxe.io.Bytes;
import haxe.io.Path;
import js.Browser;
import js.html.Blob;
import js.html.CanvasElement;
import js.html.CanvasRenderingContext2D;
import js.html.Event;
import js.html.URL;
import js.html.VideoElement;
import openfl.display.BitmapData;

/**
 * HTML5 video sprite backed by the browser's native HTMLVideoElement.
 * This does NOT replace hxvlc, nor does hxvlc replace this.
 * hxvlc only works on native and does not work on HTML5!
 */
@:nullSafety
class FlxVideo extends FunkinSprite
{
  public var bitmap(default, null):FlxVideoBitmap;

  var videoElement:VideoElement;
  var frameCanvas:Null<CanvasElement> = null;
  var frameContext:Null<CanvasRenderingContext2D> = null;
  var frameBitmap:Null<BitmapData> = null;
  var sourceUrl:Null<String> = null;
  var ownsSourceUrl:Bool = false;
  var hasSource:Bool = false;
  var formatSetupSent:Bool = false;
  var endEventSent:Bool = false;
  var stoppedEventSent:Bool = true;
  var errorEventSent:Bool = false;
  var destroyed:Bool = false;
  var volumeListenerAdded:Bool = false;
  var playbackVolume:Float = 1;
  var videoFrameCallbackId:Null<Int> = null;

  public function new(x:Float = 0, y:Float = 0)
  {
    super(x, y);

    videoElement = cast Browser.document.createElement('video');
    bitmap = new FlxVideoBitmap(this);

    makeGraphic(1, 1, FlxColor.TRANSPARENT);

    videoElement.controls = false;
    videoElement.autoplay = false;
    videoElement.preload = 'auto';
    videoElement.muted = false;
    js.Syntax.code("{0}.playsInline = true", videoElement);
    js.Syntax.code("{0}.disablePictureInPicture = true", videoElement);

    videoElement.addEventListener('loadedmetadata', onLoadedMetadata);
    videoElement.addEventListener('loadeddata', onLoadedData);
    videoElement.addEventListener('playing', onPlaying);
    videoElement.addEventListener('pause', onPaused);
    videoElement.addEventListener('ended', onEnded);
    videoElement.addEventListener('error', onError);
    videoElement.addEventListener('timeupdate', onTimeUpdate);
    videoElement.addEventListener('durationchange', onDurationChange);
    videoElement.addEventListener('seeked', onSeeked);

    bitmap.onOpening.add(function():Void
    {
      if (PlayState.instance != null) bitmap.rate = PlayState.instance.playbackRate;
    });

    FunkinSound.onVolumeChanged.add(onVolumeChanged);
    volumeListenerAdded = true;
    onVolumeChanged(FlxG.sound.muted ? 0 : FlxG.sound.volume);
  }

  /**
   * Load a URL, a cached asset path, or encoded video bytes.
   */
  public function load(location:Dynamic, ?options:Array<String>):Bool
  {
    if (destroyed || location == null) return false;

    if (Std.isOfType(location, Bytes))
    {
      return loadBytes(location, '');
    }

    final rawPath:String = Std.string(location);
    if (rawPath == '') return false;

    if (Std.isOfType(location, String) && FunkinAssetCache.instance.hasBytes(rawPath))
    {
      final cachedBytes = FunkinAssetCache.instance.getBytes(rawPath);
      if (cachedBytes != null)
      {
        return loadBytes(cachedBytes, getMimeType(Path.extension(rawPath)));
      }
    }

    if (isDirectSource(rawPath))
    {
      return startSource(rawPath, false);
    }

    return loadAsset(resolveAssetPath(rawPath));
  }

  /**
   * Load a video from the game's asset system.
   */
  public function loadAsset(assetPath:AssetPath):Bool
  {
    if (destroyed || assetPath == null) return false;

    try
    {
      final bytes:Bytes = Assets.getBytes(assetPath);
      final source:String = createObjectUrl(bytes, getMimeType(assetPath.ext));
      return startSource(source, true);
    }
    catch (error:Dynamic)
    {
      dispatchError('Could not load video asset "${assetPath}": ${Std.string(error)}');
      return false;
    }
  }

  public function precache(location:Dynamic, ?options:Array<String>):Bool
  {
    return load(location, options);
  }

  function loadBytes(bytes:Bytes, mimeType:String):Bool
  {
    return startSource(createObjectUrl(bytes, mimeType), true);
  }

  function startSource(source:String, ownsUrl:Bool):Bool
  {
    if (source == '') return false;

    releaseCurrentSource();

    hasSource = true;
    formatSetupSent = false;
    endEventSent = false;
    stoppedEventSent = true;
    errorEventSent = false;

    bitmap.onOpening.dispatch();

    // CORS
    if (StringTools.startsWith(source, 'http://') || StringTools.startsWith(source, 'https://'))
    {
      videoElement.setAttribute('crossorigin', 'anonymous');
    }
    else
    {
      videoElement.removeAttribute('crossorigin');
    }

    sourceUrl = source;
    ownsSourceUrl = ownsUrl;
    videoElement.src = source;
    videoElement.load();
    return true;
  }

  function releaseCurrentSource():Void
  {
    cancelVideoFrame();
    videoElement.pause();
    videoElement.removeAttribute('src');
    videoElement.load();

    if (ownsSourceUrl && sourceUrl != null)
    {
      URL.revokeObjectURL(sourceUrl);
    }

    sourceUrl = null;
    ownsSourceUrl = false;
    hasSource = false;
  }

  function createObjectUrl(bytes:Bytes, mimeType:String):String
  {
    final blob:Blob = js.Syntax.code("new Blob([{0}], { type: {1} })", bytes.getData(), mimeType);
    return URL.createObjectURL(blob);
  }

  // I'm not so sorry.

  static function isDirectSource(path:String):Bool
  {
    return
      StringTools.startsWith(path, 'http://')
      || StringTools.startsWith(path, 'https://')
      || StringTools.startsWith(path, 'blob:')
      || StringTools.startsWith(path, 'data:')
      || StringTools.startsWith(path, 'file://');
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
      case 'ogv' | 'ogg':
        'video/ogg';
      case 'avi':
        'video/x-msvideo';
      case 'mpg' | 'mpeg':
        'video/mpeg';
      case '3gp':
        'video/3gpp';
      case 'm4v':
        'video/mp4';
      case 'm3u8':
        'application/vnd.apple.mpegurl';
      default:
        'video/mp4';
    }
  }

  public function play():Bool
  {
    if (destroyed || !hasSource) return false;

    js.Syntax.code("{0}.play().catch({1})", videoElement, function(error:Dynamic):Void
    {
      if (!destroyed) dispatchError('HTMLVideoElement.play() failed: ${Std.string(error)}');
    });

    return true;
  }

  public function pause():Void
  {
    if (destroyed || !hasSource) return;

    cancelVideoFrame();
    videoElement.pause();
  }

  public function resume():Void
  {
    play();
  }

  public function stop():Void
  {
    if (!hasSource) return;

    cancelVideoFrame();
    videoElement.pause();

    if (videoElement.readyState >= 1 && videoElement.seekable.length > 0)
    {
      videoElement.currentTime = videoElement.seekable.start(0);
    }

    dispatchStopped();
  }

  public function togglePaused():Void
  {
    if (!hasSource) return;

    if (videoElement.paused) resume();
    else
      pause();
  }

  function onLoadedMetadata(event:Event):Void
  {
    if (destroyed || !hasSource) return;

    if (videoElement.videoWidth <= 0 || videoElement.videoHeight <= 0)
    {
      dispatchError('The loaded media does not contain a video track.');
      return;
    }

    setupFrameBuffer(videoElement.videoWidth, videoElement.videoHeight);
  }

  function onLoadedData(event:Event):Void
  {
    if (destroyed || !hasSource) return;

    if (videoElement.videoWidth > 0 && videoElement.videoHeight > 0)
    {
      setupFrameBuffer(videoElement.videoWidth, videoElement.videoHeight);
      renderCurrentFrame();
    }
  }

  function setupFrameBuffer(width:Int, height:Int):Void
  {
    if (width <= 0 || height <= 0) return;
    if (frameCanvas != null && frameCanvas.width == width && frameCanvas.height == height)
    {
      dispatchFormatSetup();
      return;
    }

    final canvas:CanvasElement = cast Browser.document.createElement('canvas');
    canvas.width = width;
    canvas.height = height;

    final context:Null<CanvasRenderingContext2D> = canvas.getContext2d();
    if (context == null)
    {
      dispatchError('Could not create a 2D canvas context for video rendering.');
      return;
    }

    context.imageSmoothingEnabled = antialiasing;

    final bitmapData:Null<BitmapData> = BitmapData.fromCanvas(canvas);
    if (bitmapData == null)
    {
      dispatchError('Could not create BitmapData from the video frame canvas.');
      return;
    }

    frameCanvas = canvas;
    frameContext = context;
    frameBitmap = bitmapData;
    loadBitmapData(bitmapData, false);
    dispatchFormatSetup();
  }

  function requestVideoFrame():Void
  {
    if (destroyed || !hasSource || videoElement.paused || videoElement.ended || videoFrameCallbackId != null) return;
    videoFrameCallbackId = js.Syntax.code("{0}.requestVideoFrameCallback({1})", videoElement, onVideoFrame);
  }

  function cancelVideoFrame():Void
  {
    final callbackId:Null<Int> = videoFrameCallbackId;
    if (callbackId == null) return;

    js.Syntax.code("{0}.cancelVideoFrameCallback({1})", videoElement, callbackId);
    videoFrameCallbackId = null;
  }

  function onVideoFrame(_now:Float, _metadata:Dynamic):Void
  {
    videoFrameCallbackId = null;
    if (destroyed || !hasSource) return;

    requestVideoFrame();
    renderCurrentFrame();
  }

  function dispatchFormatSetup():Void
  {
    if (formatSetupSent) return;

    formatSetupSent = true;
    bitmap.onFormatSetup.dispatch();
    bitmap.onVideoFormatSetup.dispatch();
  }

  function renderCurrentFrame():Void
  {
    if (destroyed || frameCanvas == null || frameContext == null || frameBitmap == null) return;
    if (videoElement.readyState < 2 || videoElement.videoWidth <= 0 || videoElement.videoHeight <= 0) return;

    if (frameCanvas.width != videoElement.videoWidth || frameCanvas.height != videoElement.videoHeight)
    {
      setupFrameBuffer(videoElement.videoWidth, videoElement.videoHeight);
      if (frameCanvas == null || frameContext == null || frameBitmap == null) return;
    }

    frameContext.drawImage(videoElement, 0, 0, frameCanvas.width, frameCanvas.height);

    frameBitmap.image.dirty = true;
    frameBitmap.image.version++;
  }

  function onPlaying(event:Event):Void
  {
    if (destroyed) return;

    endEventSent = false;
    stoppedEventSent = false;
    bitmap.onPlaying.dispatch();
    requestVideoFrame();
  }

  function onPaused(event:Event):Void
  {
    cancelVideoFrame();
    if (destroyed || videoElement.ended) return;
    bitmap.onPaused.dispatch();
  }

  function onSeeked(event:Event):Void
  {
    if (destroyed || !hasSource) return;
    renderCurrentFrame();
  }

  function onEnded(event:Event):Void
  {
    cancelVideoFrame();
    if (destroyed) return;

    if (!endEventSent)
    {
      endEventSent = true;
      bitmap.onEndReached.dispatch();
    }

    dispatchStopped();
  }

  function onError(event:Event):Void
  {
    cancelVideoFrame();
    if (destroyed) return;

    final mediaError:Dynamic = videoElement.error;
    final message:String = mediaError == null ? 'The browser could not load or decode the video.' : 'HTMLMediaError(${mediaError.code}): ${mediaError.message ?? 'Unknown media error'}';

    dispatchError(message);
  }

  function onTimeUpdate(event:Event):Void
  {
    if (destroyed) return;

    bitmap.onTimeChanged.dispatch(bitmap.time);
    bitmap.onPositionChanged.dispatch(bitmap.position);
  }

  function onDurationChange(event:Event):Void
  {
    if (!destroyed) bitmap.onLengthChanged.dispatch(bitmap.length);
  }

  function dispatchError(message:String):Void
  {
    if (errorEventSent || destroyed) return;

    errorEventSent = true;
    bitmap.onEncounteredError.dispatch(message);
  }

  function dispatchStopped():Void
  {
    if (stoppedEventSent) return;

    stoppedEventSent = true;
    bitmap.onStopped.dispatch();
  }

  function onVolumeChanged(value:Float):Void
  {
    setPlaybackVolume(value);
  }

  function setPlaybackVolume(value:Float):Float
  {
    playbackVolume = Math.max(0, Math.min(1, value));
    videoElement.volume = playbackVolume;
    return value;
  }

  function setPlaybackRate(value:Float):Float
  {
    if (!Math.isFinite(value) || value <= 0) return videoElement.playbackRate;

    videoElement.playbackRate = value;
    return value;
  }

  function setVideoSmoothing(value:Bool):Void
  {
    if (frameContext != null) frameContext.imageSmoothingEnabled = value;
  }

  @:noCompletion
  public function disposeVideo():Void
  {
    destroy();
  }

  override function kill():Void
  {
    pause();
    super.kill();
  }

  override function revive():Void
  {
    super.revive();
    resume();
  }

  @:nullSafety(Off)
  override function set_antialiasing(value:Bool):Bool
  {
    if (bitmap != null) bitmap.smoothing = value;
    return antialiasing = value;
  }

  override function destroy():Void
  {
    if (destroyed) return;
    destroyed = true;

    if (volumeListenerAdded)
    {
      FunkinSound.onVolumeChanged.remove(onVolumeChanged);
      volumeListenerAdded = false;
    }

    videoElement.removeEventListener('loadedmetadata', onLoadedMetadata);
    videoElement.removeEventListener('loadeddata', onLoadedData);
    videoElement.removeEventListener('playing', onPlaying);
    videoElement.removeEventListener('pause', onPaused);
    videoElement.removeEventListener('ended', onEnded);
    videoElement.removeEventListener('error', onError);
    videoElement.removeEventListener('timeupdate', onTimeUpdate);
    videoElement.removeEventListener('durationchange', onDurationChange);
    videoElement.removeEventListener('seeked', onSeeked);

    releaseCurrentSource();

    frameCanvas = null;
    frameContext = null;
    frameBitmap = null;

    super.destroy();
  }
}
#end
