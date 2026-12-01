package funkin.modding.compat;

import flixel.FlxSprite;
import flixel.util.FlxSignal;
import funkin.assets.ValidatedPaths as Paths;
import funkin.play.PlayState;
import funkin.play.song.Song;
import funkin.play.cutscene.VideoCutscene as NewVideoCutscene;
import funkin.graphics.video.platform.IPlatformVideo;
import funkin.graphics.video.platform.NativeVideo;
import funkin.modding.compat.CutsceneType;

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

  static var cutsceneType(get, never):OldCutsceneType;

  static function get_cutsceneType():OldCutsceneType
  {
    if (PlayState.instance == null || PlayState.instance.currentSong == null)
    {
      return OldCutsceneType.STARTING;
    }

    final songState:SongState = PlayState.instance.currentSong.songState.currentStateId;
    switch (songState)
    {
      case SongState.Playing:
        return OldCutsceneType.MIDSONG;
      case SongState.Ending:
        return OldCutsceneType.ENDING;
      default:
        return OldCutsceneType.STARTING;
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
  public static var onVideoStarted:FlxSignal = new FlxSignal();

  /**
   * Called if the video is paused.
   */
  public static var onVideoPaused:FlxSignal = new FlxSignal();

  /**
   * Called if the video is resumed.
   */
  public static var onVideoResumed:FlxSignal = new FlxSignal();

  /**
   * Called if the video is restarted. onVideoStarted is not called.
   */
  public static var onVideoRestarted:FlxSignal = new FlxSignal();

  /**
   * Called when the video is ended or skipped.
   */
  public static var onVideoEnded:FlxSignal = new FlxSignal();

  /**
   * The default callback used when a cutscene is finished.
   */
  static function onCutsceneFinish(currentCutsceneType:OldCutsceneType):Void
  {
    switch (cutsceneType)
    {
      case OldCutsceneType.STARTING:
        PlayState.instance.startCountdown();
      case OldCutsceneType.ENDING:
        PlayState.instance.endSong(true); // true = right goddamn now
      case OldCutsceneType.MIDSONG:
        // Do nothing.
        // throw "Not implemented!";
    }
  }

  /**
   * Play a video cutscene.
   * TODO: Currently this is hardcoded to start the countdown after the video is done.
   *
   * @param assetPath The path to the video file. Use Paths.file(path) to get the correct path.
   * @param cutseneType The type of cutscene to play, determines what the game does after. Defaults to `OldCutsceneType.STARTING`.
   */
  public static function play(assetPath:Dynamic,
    cutsceneType:OldCutsceneType = STARTING):Void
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

    onVideoStarted.dispatch();

    cutscene?.onCutscenePaused.add(() -> onVideoPaused.dispatch());
    cutscene?.onCutsceneResumed.add(() -> onVideoResumed.dispatch());
    cutscene?.onCutsceneRestarted.add(() -> onVideoRestarted.dispatch());
    cutscene?.onCutsceneEnded.add(() ->
    {
      onVideoEnded.dispatch();

      onVideoStarted.removeAll();
      onVideoPaused.removeAll();
      onVideoResumed.removeAll();
      onVideoRestarted.removeAll();
      onVideoEnded.removeAll();
    });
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
