package funkin.modding.compat;

import flixel.FlxSprite;
import flixel.util.FlxSignal;
import funkin.assets.ValidatedPaths as Paths;
import funkin.play.PlayState;
import funkin.play.song.Song;
import funkin.play.cutscene.VideoCutscene as NewVideoCutscene;
import funkin.graphics.video.platform.IPlatformVideo;
import funkin.graphics.video.platform.NativeVideo;

//
// ~PATHS~
//
@:access(funkin.play.cutscene.VideoCutscene)
class VideoCutscene
{
  public static var cutscene(get, never):NewVideoCutscene;

  public static function get_cutscene():NewVideoCutscene
  {
    final targetCutscene:NewVideoCutscene = cast PlayState.instance?.cutscenePlayer.currentCutscene;

    return targetCutscene;
  }

  #if hxvlc
  @:noCompletion
  static var DEFAULT_LANGUAGE(get, never):String;

  static function get_DEFAULT_LANGUAGE():String
  {
    return NativeVideo.DEFAULT_LANGUAGE;
  }
  #end

  static var blackScreen(get, never):FlxSprite;

  static function get_blackScreen():FlxSprite
  {
    trace('blackScreen does not exist anymore.');

    return null;
  }

  static var cutsceneType(get, never):CutsceneType;

  static function get_cutsceneType():CutsceneType
  {
    if (PlayState.instance == null || PlayState.instance.currentSong == null)
    {
      return CutsceneType.STARTING;
    }

    final songState:SongState = PlayState.instance.currentSong.songState.currentStateId;
    switch (songState)
    {
      case SongState.Playing:
        return CutsceneType.MIDSONG;
      case SongState.Ending:
        return CutsceneType.ENDING;
      default:
        return CutsceneType.STARTING;
    }
  }

  static var vid(get, never):IPlatformVideo;

  static function get_vid():IPlatformVideo
  {
    return cutscene?.video;
  }

  /**
   * Called when the video is started.
   */
  public static var onVideoStarted(get, never):FlxSignal;

  static function get_onVideoStarted():FlxSignal
  {
    return cutscene?.onCutsceneStarted;
  }

  /**
   * Called if the video is paused.
   */
  public static var onVideoPaused(get, never):FlxSignal;

  static function get_onVideoPaused():FlxSignal
  {
    return cutscene?.onCutscenePaused;
  }

  /**
   * Called if the video is resumed.
   */
  public static var onVideoResumed(get, never):FlxSignal;

  static function get_onVideoResumed():FlxSignal
  {
    return cutscene?.onCutsceneResumed;
  }

  /**
   * Called if the video is restarted. onVideoStarted is not called.
   */
  public static var onVideoRestarted(get, never):FlxSignal;

  static function get_onVideoRestarted():FlxSignal
  {
    return cutscene?.onCutsceneRestarted;
  }

  /**
   * Called when the video is ended or skipped.
   */
  public static var onVideoEnded(get, never):FlxSignal;

  static function get_onVideoEnded():FlxSignal
  {
    return cutscene?.onCutsceneEnded;
  }

  /**
   * The default callback used when a cutscene is finished.
   */
  static function onCutsceneFinish(currentCutsceneType:CutsceneType):Void
  {
    switch (cutsceneType)
    {
      case CutsceneType.STARTING:
        PlayState.instance.startCountdown();
      case CutsceneType.ENDING:
        PlayState.instance.endSong(true); // true = right goddamn now
      case CutsceneType.MIDSONG:
        // Do nothing.
        // throw "Not implemented!";
    }
  }

  /**
   * Play a video cutscene.
   * TODO: Currently this is hardcoded to start the countdown after the video is done.
   *
   * @param assetPath The path to the video file. Use Paths.file(path) to get the correct path.
   * @param cutseneType The type of cutscene to play, determines what the game does after. Defaults to `CutsceneType.STARTING`.
   */
  public static function play(assetPath:Dynamic,
    cutsceneType:CutsceneType = STARTING):Void
  {
    if (PlayState.instance == null)
    {
      return;
    }

    if (Std.isOfType(assetPath, AssetPath))
    {
      PlayState.instance.cutscenePlayer.playVideoCutscene('video', assetPath, onCutsceneFinish.bind(cutsceneType));
    }
    else if (Std.isOfType(assetPath, String))
    {
      var rawPath:String = haxe.io.Path.withoutExtension(assetPath).replace('assets/', '');
      var videoPath:AssetPath = Paths.video(rawPath);

      trace('Playing video cutscene at ${videoPath.toString()}');

      // Paths.video() has its own compat.
      PlayState.instance.cutscenePlayer.playVideoCutscene('video', videoPath, onCutsceneFinish.bind(cutsceneType));
    }
    else
    {
      throw 'Input is not a valid AssetPath, did you call Paths.video()?';
    }
  }

  /**
   * @return Whether a video cutscene is currently playing.
   */
  public static function isPlaying():Bool
  {
    return cutscene?.isPlaying();
  }

  /**
   * Restart the current video cutscene from the beginning.
   */
  public static function restartVideo():Void
  {
    cutscene?.video?.restartPlayback();
  }

  /**
   * Pause the current video cutscene.
   */
  public static function pauseVideo():Void
  {
    cutscene?.video?.pausePlayback();
  }

  /**
   * Hide the current video cutscene.
   */
  public static function hideVideo():Void
  {
    cutscene?.video?.hideBitmap();
  }

  /**
   * Show the current video cutscene, if it is hidden.
   */
  public static function showVideo():Void
  {
    cutscene?.video?.showBitmap();
  }

  /**
   * Resume the current video cutscene, if it is paused.
   */
  public static function resumeVideo():Void
  {
    cutscene?.video?.resumePlayback();
  }

  /**
   * Finish the active video cutscene. Done when the video is finished or when the player skips the cutscene.
   * @param transitionTime The duration of the transition to the next state. Defaults to 0.5 seconds (this time is always used when cancelling the video).
   * @param finishCutscene The callback to call when the transition is finished.
   */
  public static function finishVideo(transitionTime:Float = 0.5):Void
  {
    cutscene?.endCutscene();
  }

  /**
   * Destroy the active cutscene, if any. Separate from finishVideo() so that it doesn't trigger onCutsceneFinish().
   */
  public static function destroyVideo():Void
  {
    cutscene?.destroy();
  }
}
