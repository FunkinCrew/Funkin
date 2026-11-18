package funkin.play.cutscene;

import funkin.modding.events.ScriptEvent;
import funkin.graphics.FunkinSprite;
import funkin.graphics.video.platform.IPlatformVideo;
#if html5
import funkin.graphics.video.platform.WebVideo;
#end
#if hxvlc
import funkin.graphics.video.platform.NativeVideo;
#end

/**
 * TODO: Video queues.
 * TODO: Fake cutouts.
 */
class VideoCutscene extends Cutscene
{
  /**
   * The actual video sprite.
   */
  public var video:IPlatformVideo;

  /**
   * Asset path of the video.
   */
  public var assetPath:AssetPath;

  /**
   * Gets the class of a scripted video cutscene by id.
   * @param id id of the cutscene.
   */
  public static function getScriptedCutscene(id:String):Null<VideoCutscene>
  {
    if (id == null || id == '') return null;

    var allScriptedCutscenes:Array<String> = VideoCutscene.listScriptClasses();
    for (cutsceneClass in allScriptedCutscenes)
    {
      var cutscene:Null<VideoCutscene> = null;
      try
      {
        cutscene = VideoCutscene.scriptInit(cutsceneClass, 'unknown');
      }
      catch (e:Dynamic)
      {
        trace('Failed to construct scripted video cutscene $cutsceneClass: $e');
      }

      if (cutscene == null)
      {
        continue;
      }

      if (id == cutscene.cutsceneId)
      {
        return cutscene;
      }
    }

    return null;
  }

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

  override public function onCreate(event:ScriptEvent):Void
  {
    super.onCreate(event);

    #if html5
    video = new WebVideo();
    #end

    #if hxvlc
    video = new NativeVideo();
    #end

    var result:Bool = video.loadAsset(assetPath, endCutscene);

    if (!result)
    {
      throw 'Failed loading video cutscene! Ending it instead.';

      endCutscene();

      return;
    }
  }

  override public function onCutsceneStart(event:CutsceneScriptEvent):Void
  {
    if (video == null)
    {
      throw 'Failed to play video custcene';

      endCutscene();

      return;
    }

    video.startPlayback();
  }

  override public function onCutsceneRestart(event:CutsceneScriptEvent):Void
  {
    if (video == null)
    {
      throw 'Failed to restart video custcene';

      endCutscene();

      return;
    }

    video.restartPlayback();
  }

  override public function onCutscenePause(event:CutsceneScriptEvent):Void
  {
    if (video == null)
    {
      throw 'Failed to pause video custcene';

      endCutscene();

      return;
    }

    video.pausePlayback();
  }

  override public function onCutsceneResume(event:CutsceneScriptEvent):Void
  {
    if (video == null)
    {
      throw 'Failed to resume video custcene';

      endCutscene();

      return;
    }

    video.resumePlayback();
  }

  /**
   * @return Whether a video cutscene is currently playing.
   */
  public function isPlaying():Bool
  {
    return video != null;
  }
}
