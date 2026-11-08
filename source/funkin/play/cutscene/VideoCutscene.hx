package funkin.play.cutscene;

import funkin.graphics.FunkinSprite;
#if html5
import funkin.graphics.video.FlxVideo;
#end
#if hxvlc
import funkin.graphics.video.FunkinVideoSprite;
#end

class VideoCutscene extends Cutscene
{
  #if hxvlc
  @:noCompletion
  static final DEFAULT_LANGUAGE:String = 'English';
  #end

  #if html5
  public var vid:FlxVideo;
  #end
  #if hxvlc
  public var vid:FunkinVideoSprite;
  #end
  public var assetPath:AssetPath;

  public function new(id:String, type:CutsceneType, assetPath:AssetPath)
  {
    #if NO_FEATURE_VIDEO_PLAYBACK
    trace(' WARNING '.warning() + ' Video playback is not enabled. Calling end cutscene instead.');

    endCutscene();

    return;
    #end

    if (assetPath == null)
    {
      throw 'Input is not a valid AssetPath, did you call Paths.video()?';

      endCutscene();

      return;
    }

    if (!assetPath.exists())
    {
      // Display a popup.
      funkin.util.WindowUtil.showError('Error loading video', 'Video file does not exist: ${assetPath.toString()}');
      trace('Video file does not exist: ${assetPath.toString()}');

      endCutscene();
    }
    else
    {
      trace('Video file available for playback: ${assetPath.toString()}');
    }

    super(id, type);

    this.assetPath = assetPath;
  }

  override public function create():Void
  {
    super.create();

    preloadVideo();

    onStarted.add(playVideo);
    onRestarted.add(restartVideo);
    onPaused.add(pauseVideo);
    onResumed.add(resumeVideo);
  }

  override public function destroy():Void
  {
    #if hxvlc
    if (vid != null)
    {
      vid.stop();
    }
    #end

    super.destroy();
  }

  override public function startCutscene():Void
  {
    playVideo();
  }

  #if html5
  function loadWebVideo():Bool
  {
    vid = new FlxVideo();

    if (vid == null)
    {
      return false;
    }

    vid.zIndex = 0;
    vid.finishCallback = endCutscene;

    add(vid);

    vid.loadVideo(assetPath.toString());

    return true;
  }
  #end

  #if hxvlc
  function loadNativeVideo(vid:FunkinVideoSprite):Bool
  {
    vid = new FunkinVideoSprite(0, 0);

    if (vid == null)
    {
      return false;
    }

    vid.zIndex = 0;
    vid.active = false;

    vid.bitmap.onVideoFormatSetup.add(function():Void
    {
      if (vid.bitmap != null && vid.bitmap.bitmapData != null)
      {
        final scale:Float = Math.min(FlxG.width / vid.bitmap.bitmapData.width, FlxG.height / vid.bitmap.bitmapData.height);

        vid.setGraphicSize(vid.bitmap.bitmapData.width * scale, vid.bitmap.bitmapData.height * scale);
        vid.updateHitbox();
        vid.screenCenter();
      }
    });

    vid.bitmap.onEncounteredError.add(function(msg:String):Void
    {
      throw msg;

      endCutscene();
    });

    vid.bitmap.onEndReached.add(endCutscene);

    add(vid);

    return vid.load(assetPath.toString(), getVideoFileOptions());
  }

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
  #end

  function preloadVideo():Void
  {
    var result:Bool;

    #if html5
    result = loadWebVideo(vid);
    #end

    #if hxvlc
    result = loadNativeVideo(vid);
    #end

    hideVideo();

    if (!result)
    {
      trace('ALERT: Could not load video cutscene!');

      endCutscene();
    }
  }

  function playVideo()
  {
    #if (html5 || hxvlc)
    if (vid == null)
    {
      endCutscene();

      return;
    };
    #end

    #if html5
    vid.playVideo();
    #end

    #if hxvlc
    vid.play();
    #end
  }

  /**
   * Restart the current video cutscene from the beginning.
   */
  public function restartVideo():Void
  {
    #if html5
    if (vid != null)
    {
      vid.restartVideo();
      vid.resumeVideo();
      onVideoRestarted.dispatch();
    }
    #end

    #if hxvlc
    if (vid != null)
    {
      vid.bitmap.time = 0;
      vid.resume();
      onVideoRestarted.dispatch();
    }
    #end
  }

  /**
   * Pause the current video cutscene.
   */
  public function pauseVideo():Void
  {
    #if html5
    if (vid != null)
    {
      vid.pauseVideo();
      onVideoPaused.dispatch();
    }
    #end

    #if hxvlc
    if (vid != null)
    {
      vid.pause();
      onVideoPaused.dispatch();
    }
    #end
  }

  /**
   * Hide the current video cutscene.
   */
  public function hideVideo():Void
  {
    #if html5
    if (vid != null)
    {
      vid.visible = false;
      blackScreen.visible = false;
    }
    #end

    #if hxvlc
    if (vid != null)
    {
      vid.visible = false;
      blackScreen.visible = false;
    }
    #end
  }

  /**
   * Show the current video cutscene, if it is hidden.
   */
  public function showVideo():Void
  {
    #if html5
    if (vid != null)
    {
      vid.visible = true;
      blackScreen.visible = false;
    }
    #end

    #if hxvlc
    if (vid != null)
    {
      vid.visible = true;
      blackScreen.visible = false;
    }
    #end
  }

  /**
   * Resume the current video cutscene, if it is paused.
   */
  public function resumeVideo():Void
  {
    #if html5
    if (vid != null)
    {
      vid.resumeVideo();
      onVideoResumed.dispatch();
    }
    #end

    #if hxvlc
    if (vid != null)
    {
      vid.resume();
      onVideoResumed.dispatch();
    }
    #end
  }

  /**
   * @return Whether a video cutscene is currently playing.
   */
  public function isPlaying():Bool
  {
    #if (html5 || hxvlc)
    return vid != null;
    #else
    return false;
    #end
  }
}
