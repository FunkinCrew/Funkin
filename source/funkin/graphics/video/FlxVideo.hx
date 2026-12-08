package funkin.graphics.video;

#if html5
import flixel.util.FlxColor;
import funkin.audio.FunkinSound;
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
@:access(openfl.net.NetStream)
@:nullSafety
class FlxVideo extends FunkinSprite
{
  var video:Video;
  var netStream:NetStream;
  var videoPath:String = "";

  /**
   * A callback to execute when the video is ready.
   */
  public var readyCallback:Null<Void->Void> = null;

  /**
   * A callback to execute when the video finishes.
   */
  public var finishCallback:Null<Void->Void> = null;

  @:nullSafety(Off)
  public function new(?videoPath:String)
  {
    super();

    @:nullSafety(Off) // Why do I to do this here as well for this to build?
    makeSolidColor(2, 2, FlxColor.TRANSPARENT);

    video = new Video();
    video.smoothing = true;
    video.x = 0;
    video.y = 0;
    video.alpha = 0;
    FlxG.game.addChild(video);

    var netConnection:NetConnection = new NetConnection();
    netConnection.connect(null);

    netStream = new NetStream(netConnection);
    netStream.client = {
      onMetaData: onClientMetaData
    };

    netConnection.addEventListener(NetStatusEvent.NET_STATUS, onNetConnectionNetStatus);

    if (videoPath != null) load(videoPath);
  }

  /**
   * Load a video from the asset cache and begin playback.
   *
   * @param videoPath The path to the video.
   * @return Whether the video was queued for playback.
   */
  public function load(?videoPath:String):Bool
  {
    if (videoPath == null) return false;

    if (!funkin.assets.Assets.exists(videoPath)) return false;

    this.videoPath = videoPath;

    netStream.play(videoPath);

    return true;
  }

  /**
   * Tell the FlxVideo to load a video file.
   *
   * @param path The path to the video.
   * @param loop Whether the video should loop or not.
   * @param muted Wheter the vudeo should be muted or bot.
   */
  public function loadVideo(path:String, loop:Bool = false, muted:Bool = false):Void
  {
    if (netStream.__video == null) return;

    netStream.__video.src = path;
    netStream.__video.loop = loop;
    netStream.__video.muted = muted;
  }

  /**
   * Tell the FlxVideo to start playback.
   */
  public function playVideo():Void
  {
    if (netStream.__video == null) return;

    netStream.__video.play();
  }

  /**
   * Tell the FlxVideo to pause playback.
   */
  public function pauseVideo():Void
  {
    if (netStream != null)
    {
      netStream.pause();
    }
  }

  /**
   * Tell the FlxVideo to resume if it is paused.
   */
  public function resumeVideo():Void
  {
    if (netStream != null)
    {
      netStream.resume();
    }
  }

  var videoAvailable:Bool = false;
  var frameTimer:Float = 0;

  static final FRAME_RATE:Float = 60;

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (frameTimer >= (1 / FRAME_RATE))
    {
      frameTimer = 0;
      // TODO: We just draw the video buffer to the sprite 60 times a second.
      // Can we copy the video buffer instead somehow?
      pixels.draw(video, antialiasing);
    }

    if (videoAvailable) frameTimer += elapsed;
  }

  /**
   * Tell the FlxVideo to seek to the beginning.
   */
  public function restartVideo():Void
  {
    if (netStream != null)
    {
      netStream.seek(0);
    }
  }

  /**
   * Tell the FlxVideo to end.
   */
  public function finishVideo():Void
  {
    removeCallbacks();

    netStream.dispose();

    FlxG.removeChild(video);

    if (finishCallback != null) finishCallback();
  }

  override public function destroy():Void
  {
    removeCallbacks();

    if (netStream != null)
    {
      netStream.dispose();

      if (FlxG.game.contains(video)) FlxG.game.removeChild(video);
    }

    super.destroy();
  }

  /**
   * Callback executed when the video stream loads.
   * @param metaData The metadata of the video
   */
  public function onClientMetaData(metaData:Dynamic):Void
  {
    video.attachNetStream(netStream);

    onVideoReady();
  }

  function onVideoReady():Void
  {
    final videoWidth:Int = video.videoWidth;
    final videoHeight:Int = video.videoHeight;

    if (videoWidth <= 0 || videoHeight <= 0)
    {
      return;
    }

    video.width = videoWidth;
    video.height = videoHeight;
    video.smoothing = true;

    makeGraphic(videoWidth, videoHeight, FlxColor.TRANSPARENT);
    setGraphicSize(FlxG.width, FlxG.height);
    updateHitbox();

    videoAvailable = true;

    addCallbacks();

    onVolumeChanged(FlxG.sound.muted ? 0 : FlxG.sound.volume);

    if (readyCallback != null) readyCallback();
  }

  function addCallbacks():Void
  {
    FunkinSound.onVolumeChanged.add(onVolumeChanged);
  }

  function removeCallbacks():Void
  {
    FunkinSound.onVolumeChanged.remove(onVolumeChanged);
  }

  function onVolumeChanged(volume:Float):Void
  {
    if (!netStream.__video.muted)
    {
      netStream.soundTransform = new SoundTransform(volume);
    }
  }

  function onNetConnectionNetStatus(event:NetStatusEvent):Void
  {
    if (event.info.code == 'NetStream.Play.Complete')
    {
      finishVideo();
    }
  }
}
#end
