package funkin.ui.charSelect;

#if (html5 || hxvlc)
import funkin.graphics.video.FunkinVideoSprite;
#end
import funkin.ui.MusicBeatSubState;
import funkin.save.Save;
import funkin.assets.Assets.AssetType;
import funkin.assets.Paths.AssetPath;

/**
 * When you first enter the character select state, it will play an introductory video opening up the lights.
 */
@:nullSafety
class IntroSubState extends MusicBeatSubState
{
  static final LIGHTS_VIDEO_PATH:AssetPath = funkin.assets.Paths.video('ui/character-select/intro');

  public static function queryAssets(type:AssetType):Array<AssetPath>
  {
    return switch (type)
    {
      case VIDEO:
        [LIGHTS_VIDEO_PATH];
      default:
        [];
    }
  }

  override public function create():Void
  {
    if (Save.instance.oldChar.value)
    {
      onLightsEnd();
      return;
    }
    // Pause existing music.
    if (FlxG.sound.music != null)
    {
      FlxG.sound.music.destroy();
      @:nullSafety(Off)
      FlxG.sound.music = null;
    }

    #if (html5 || hxvlc)
    trace('Playing video ${LIGHTS_VIDEO_PATH}');
    playVideo(LIGHTS_VIDEO_PATH.toString());
    #end

    #if NO_FEATURE_VIDEO_PLAYBACK
    onLightsEnd();
    #end
  }

  #if (html5 || hxvlc)
  var vid:Null<FunkinVideoSprite>;

  function playVideo(filePath:String):Void
  {
    // Video displays OVER the FlxState.
    vid = new FunkinVideoSprite(0, 0);
    vid.scrollFactor.set();
    vid.zIndex = 0;

    vid.bitmap?.onEncounteredError.add(function(message:String):Void
    {
      trace('[Video] Encountered an error: $message');
      onLightsEnd();
    });
    vid.bitmap?.onEndReached.add(onLightsEnd);
    vid.bitmap?.onFormatSetup.add(function():Void
    {
      final videoBitmap:Null<openfl.display.BitmapData> = vid?.bitmap?.bitmapData;
      if (vid == null || videoBitmap == null) return;

      final scale:Float = Math.min(FlxG.width / videoBitmap.width, FlxG.height / videoBitmap.height);
      vid.setGraphicSize(videoBitmap.width * scale, videoBitmap.height * scale);
      vid.updateHitbox();
      vid.screenCenter();
    });

    add(vid);

    if (vid.load(filePath)) vid.play();
    else
      onLightsEnd();
  }
  #end

  /**
   * When the lights video finishes, it will close the substate.
   */
  function onLightsEnd():Void
  {
    #if (html5 || hxvlc)
    if (vid != null)
    {
      vid.stop();
      remove(vid);
      vid.destroy();
      vid = null;
    }
    #end

    FlxG.camera.zoom = 1;
    close();
  }
}
