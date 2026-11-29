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
   * A map of resolved scripted classes by cutscene id.
   */
  public static var resolvedScriptedClasses:Map<String, Null<String>> = [];

  /**
   * The actual video sprite.
   */
  public var video:IPlatformVideo;

  /**
   * Asset path of the video.
   */
  public var assetPath:AssetPath;

  /**
   * Produce a list of all the AssetPaths that a scripted class depends on to load.
   * This is used to ensure those assets are properly cached.
   *
   * @param type The type of AssetPath to return a list of paths for.
   * @param id The id of the cutscene to get.
   * @return A list of AssetPaths of that type that the interface will use.
   */
  public static function queryAssets(type:AssetType, id:String):Array<AssetPath>
  {
    var results:Array<AssetPath> = [];

    var clsName:Null<String> = getScriptedCutsceneClass(id);
    if (clsName == null) return results;

    if (!VideoCutscene.scriptStaticHas(clsName, 'queryAssets'))
    {
      return results;
    }

    var scriptedResults:Array<AssetPath> = VideoCutscene.scriptStaticCall(clsName, 'queryAssets', [type]);
    if (scriptedResults != null) results.append(scriptedResults);

    return results;
  }

  /**
   * Gets scripted cutscene by id.
   * @param id The id of the cutscene to get.
   */
  public static function getScriptedCutscene(id:String):Null<VideoCutscene>
  {
    final cutsceneClass:Null<String> = getScriptedCutsceneClass(id);

    if (cutsceneClass == null) return null;

    var cutscene:Null<VideoCutscene> = null;
    try
    {
      cutscene = VideoCutscene.scriptInit(cutsceneClass, 'unknown');
    }
    catch (e:Dynamic)
    {
      trace('[CUTSCENE] Failed to construct scripted cutscene $cutsceneClass: $e');
    }

    return cutscene;
  }

  /**
   * Gets the class of a scripted cutscene by id.
   * @param id id of the cutscene.
   */
  public static function getScriptedCutsceneClass(id:String):Null<String>
  {
    if (id == null || id == '') return null;

    final allScriptedCutscenes:Array<String> = Cutscene.listScriptClasses();

    final resolvedClass:Null<String> = resolvedScriptedClasses.get(id);
    if (resolvedClass != null && allScriptedCutscenes.contains(resolvedClass))
    {
      return resolvedClass;
    }

    for (cutsceneClass in allScriptedCutscenes)
    {
      final cutscene:Null<VideoCutscene> = getScriptedCutscene(cutsceneClass);
      if (cutscene != null && id == cutscene.cutsceneId)
      {
        resolvedScriptedClasses.set(id, cutsceneClass);

        return cutsceneClass;
      }
    }

    return null;
  }

  public function new(id:String, assetPath:AssetPath)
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

    super(id);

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

  override public function toString():String
  {
    return 'Video Cutscene($cutsceneId)';
  }

  override public function getType():CutsceneType
  {
    return CutsceneType.VIDEO;
  }
}
