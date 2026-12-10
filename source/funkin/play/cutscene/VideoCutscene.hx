package funkin.play.cutscene;

import flixel.util.FlxColor;
import funkin.play.cutscene.type.CutsceneType;
import funkin.modding.events.ScriptEvent;
import funkin.graphics.FunkinSprite;
import funkin.graphics.video.platform.IPlatformVideo;
#if hxvlc
import funkin.graphics.video.platform.VLCVideo;
#end

/**
 * TODO: Video chains.
 * TODO: Move the fake cutouts into the vid.
 * TODO: Finish this out! too rough! Right now its a bit of a half implementation :( -Moon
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

  public function new(id:String, assetPath:AssetPath)
  {
    super(id);

    #if NO_FEATURE_VIDEO_PLAYBACK
    trace(' WARNING '.warning() + ' [CUTSCENE] Video playback is not enabled. Calling end cutscene instead.');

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
      trace('[CUTSCENE] Video file does not exist: ${assetPath.toString()}');

      endCutscene();
    }
    else
    {
      trace('[CUTSCENE] Video file available for playback: ${assetPath.toString()}');
    }

    this.assetPath = assetPath;
  }

  override public function onCreate(event:ScriptEvent):Void
  {
    super.onCreate(event);

    // Display a black screen to hide the game while the video is playing.
    final blackScreen:FunkinSprite = new FunkinSprite(-200, -200).makeSolidColor(FlxG.width * 2, FlxG.height * 2, FlxColor.BLACK);
    blackScreen.scrollFactor.set(0, 0);
    add(blackScreen);

    #if hxvlc
    final targetVideo = new VLCVideo();
    #else
    final targetVideo = null;
    #end

    if (targetVideo == null)
    {
      throw 'Failed loading video cutscene! Ending it instead.';

      endCutscene();

      return;
    }

    video = targetVideo;

    var result:Bool = video.loadAsset(assetPath, endCutscene);

    if (!result)
    {
      throw 'Failed loading video cutscene! Ending it instead.';

      endCutscene();

      return;
    }

    add(targetVideo);
  }

  override public function onCutsceneStart(event:CutsceneScriptEvent):Void
  {
    super.onCutsceneStart(event);

    if (video == null)
    {
      throw 'Failed to play video custcene';

      endCutscene();

      return;
    }

    // On a restart, the base class calls startCutscene() for us; restart playback instead of starting it a second time.
    if (restarting)
    {
      video.restartPlayback();
    }
    else
    {
      video.startPlayback();
    }
  }

  override public function onCutscenePause(event:CutsceneScriptEvent):Void
  {
    super.onCutscenePause(event);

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
    super.onCutsceneResume(event);

    if (video == null)
    {
      throw 'Failed to resume video custcene';

      endCutscene();

      return;
    }

    video.resumePlayback();
  }

  override public function updateChildren():Void
  {
    for (child in children)
    {
      if (child != null && child.exists && child.cameras != cameras) child.cameras = cameras;
    }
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
