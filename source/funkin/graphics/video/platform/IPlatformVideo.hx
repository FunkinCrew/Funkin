package funkin.graphics.video.platform;

/**
 * Interface for shared functions between platform specific video methods.
 */
interface IPlatformVideo
{
  /**
   * Loads the video and hides it to be ready to play later.
   * @param assetPath Path to the video asset.
   * @param finishCallback The callback to play on playback end.
   */
  public function loadAsset(assetPath:AssetPath, finishCallback:Void->Void):Bool;

  /**
   * Plays the video.
   * Loads it if it weren't preloaded already.
   */
  public function startPlayback():Void;

  /**
   * Restarts the video.
   */
  public function restartPlayback():Void;

  /**
   * Pauses the video.
   */
  public function pausePlayback():Void;

  /**
   * Resumes the video.
   */
  public function resumePlayback():Void;

  /**
   * Hides the video.
   */
  public function hideBitmap():Void;

  /**
   * Shows the video.
   */
  public function showBitmap():Void;
}
