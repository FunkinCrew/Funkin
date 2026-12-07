package funkin.graphics.video.platform;

#if html5
import funkin.graphics.video.FlxVideo;

/**
 * HTML5 implementation of a video.
 */
class WebVideo extends FlxVideo implements IPlatformVideo
{
  /**
   * Loads the video and hides it to be ready to play later.
   * @param assetPath Path to the video asset.
   */
  public function loadAsset(assetPath:AssetPath, finishCallback:Void->Void):Bool
  {
    this.zIndex = 0;
    this.finishCallback = finishCallback;

    loadVideo(assetPath.toString());

    pausePlayback();
    hideBitmap();

    return true;
  }

  /**
   * Plays the video.
   */
  public function startPlayback():Void
  {
    playVideo();
    showBitmap();
  }

  /**
   * Restarts the video.
   */
  public function restartPlayback():Void
  {
    restartVideo();
    resumeVideo();
  }

  /**
   * Pauses the video.
   */
  public function pausePlayback():Void
  {
    pauseVideo();
  }

  /**
   * Resumes the video.
   */
  public function resumePlayback():Void
  {
    resumeVideo();
  }

  /**
   * Hides the video.
   */
  public function hideBitmap():Void
  {
    visible = false;
  }

  /**
   * Shows the video.
   */
  public function showBitmap():Void
  {
    visible = true;
  }
}
#end
