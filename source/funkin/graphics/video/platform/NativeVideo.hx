package funkin.graphics.video.platform;

#if hxvlc
import funkin.graphics.video.FunkinVideoSprite;

/**
 * HxVlc implementation of a video.
 */
class NativeVideo extends FunkinVideoSprite implements IPlatformVideo
{
  /**
   * Default audio and subtitle language.
   */
  @:noCompletion
  public static final DEFAULT_LANGUAGE:String = 'English';

  /**
   * Loads the video and hides it to be ready to play later.
   * @param assetPath Path to the video asset.
   */
  public function loadAsset(assetPath:AssetPath, finishCallback:Void->Void):Bool
  {
    zIndex = 0;

    precache(assetPath.toString(), getVideoFileOptions());

    if (bitmap == null)
    {
      trace('Could not load native video!');

      return false;
    }

    bitmap.onFormatSetup.add(function():Void
    {
      if (bitmap != null && bitmap.bitmapData != null)
      {
        final scale:Float = Math.min(FlxG.width / bitmap.bitmapData.width, FlxG.height / bitmap.bitmapData.height);

        setGraphicSize(bitmap.bitmapData.width * scale, bitmap.bitmapData.height * scale);
        updateHitbox();
        screenCenter();
      }
    });

    if (finishCallback != null)
    {
      bitmap.onEncounteredError.add(function(msg:String):Void
      {
        throw msg;

        finishCallback();
      });
    }

    if (finishCallback != null)
    {
      bitmap.onEndReached.add(finishCallback);
    }

    return true;
  }

  /**
   * Gets options for loading the video file.
   */
  function getVideoFileOptions():Array<String>
  {
    #if FEATURE_VIDEO_SUBTITLES
    final fileOptions:Array<String> = [];

    if (funkin.options.Subtitles.value)
    {
      fileOptions.push(':sub-language=$DEFAULT_LANGUAGE');
    }
    else
    {
      fileOptions.push(':sub-language=none');
    }

    fileOptions.push(':audio-language=$DEFAULT_LANGUAGE');

    return fileOptions;
    #end

    return [];
  }

  /**
   * Plays the video.
   */
  public function startPlayback():Void
  {
    if (bitmap == null)
    {
      return;
    }

    play();
    showBitmap();
  }

  /**
   * Restarts the video.
   */
  public function restartPlayback():Void
  {
    if (bitmap == null)
    {
      return;
    }

    bitmap.time = 0;
    resume();
  }

  /**
   * Pauses the video.
   */
  public function pausePlayback():Void
  {
    if (bitmap == null)
    {
      return;
    }

    pause();
  }

  /**
   * Resumes the video.
   */
  public function resumePlayback():Void
  {
    if (bitmap == null)
    {
      return;
    }

    resume();
  }

  /**
   * Hides the video.
   */
  public function hideBitmap():Void
  {
    if (bitmap == null)
    {
      return;
    }

    visible = false;
  }

  /**
   * Shows the video.
   */
  public function showBitmap():Void
  {
    if (bitmap == null)
    {
      return;
    }

    visible = true;
  }
}
#end
