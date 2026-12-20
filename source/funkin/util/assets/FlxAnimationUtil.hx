package funkin.util.assets;

import flixel.FlxSprite;
import funkin.graphics.FunkinSprite;
import flixel.graphics.frames.FlxFramesCollection;
import flixel.graphics.frames.FlxFrame;
import funkin.data.animation.AnimationData;

@:nullSafety
class FlxAnimationUtil
{
  /**
   * Properly adds an animation to a sprite based on the provided animation data.
   */
  public static function addAtlasAnimation(target:FlxSprite, anim:AnimationData):Void
  {
    if (anim.prefix == null) return;

    var frameRate:Int = anim.frameRate ?? 24;
    var looped:Bool = anim.looped ?? false;
    var flipX:Bool = anim.flipX ?? false;
    var flipY:Bool = anim.flipY ?? false;

    if (anim.frameIndices != null && anim.frameIndices.length > 0)
    {
      target.animation.addByIndices(anim.name, anim.prefix, anim.frameIndices, '', frameRate, looped, flipX, flipY);
    }
    else
    {
      target.animation.addByPrefix(anim.name, anim.prefix, frameRate, looped, flipX, flipY);
    }
  }

  /**
   * Adds an animation using frames from a specific atlas while registering their indices
   * against the target's combined frame collection. This allows multiple atlases to
   * contain identical animation prefixes without selecting frames from the wrong atlas.
   *
   * @param target The sprite receiving the animation.
   * @param anim The animation data containing its prefix and frame settings.
   * @param sourceFrames The frame collection belonging to the animation's asset.
   * @param combinedFrames The combined frame collection assigned to the target.
   */
  public static function addAtlasAnimationFromFrames(target:FlxSprite, anim:AnimationData, sourceFrames:FlxFramesCollection, combinedFrames:FlxFramesCollection):Void
  {
    if (anim.prefix == null) return;

    var frameRate:Int = anim.frameRate ?? 24;
    var looped:Bool = anim.looped ?? false;
    var flipX:Bool = anim.flipX ?? false;
    var flipY:Bool = anim.flipY ?? false;

    var sourceAnimFrames:Array<FlxFrame> = sourceFrames.getAllByPrefix(anim.prefix);

    if (sourceAnimFrames.length == 0) return;

    var firstName = sourceAnimFrames[0].name;
    if (firstName == null) return;

    var postIndex = firstName.indexOf(".", anim.prefix.length);
    var suffix = firstName.substring(postIndex == -1 ? firstName.length : postIndex);

    FlxFrame.sortFrames(sourceAnimFrames, anim.prefix, suffix);

    if (anim.frameIndices != null && anim.frameIndices.length > 0)
    {
      var selectedFrames:Array<FlxFrame> = [];

      for (index in anim.frameIndices)
      {
        for (frame in sourceAnimFrames)
        {
          var name = frame.name;
          if (name == null) continue;

          var frameIndex = Std.parseInt(name.substring(anim.prefix.length, name.length - suffix.length));

          if (frameIndex == index)
          {
            selectedFrames.push(frame);
            break;
          }
        }
      }

      sourceAnimFrames = selectedFrames;
    }

    var combinedIndices:Array<Int> = [];

    for (frame in sourceAnimFrames)
    {
      var combinedIndex = combinedFrames.frames.indexOf(frame);

      if (combinedIndex != -1)
        combinedIndices.push(combinedIndex);
    }

    if (combinedIndices.length == 0) return;

    target.animation.add(anim.name, combinedIndices, frameRate, looped, flipX, flipY);
  }

  /**
   * Properly adds an animation to a texture atlas sprite based on the provided animation data.
   */
  public static function addTextureAtlasAnimation(target:FunkinSprite, anim:AnimationData):Void
  {
    if (!target.isAnimate) return;
    if (anim.prefix == null) return;

    var frameRate:Int = anim.frameRate ?? 24;
    var looped:Bool = anim.looped ?? false;
    var flipX:Bool = anim.flipX ?? false;
    var flipY:Bool = anim.flipY ?? false;
    var animType:String = anim.animType ?? "framelabel";

    if (anim.frameIndices != null && anim.frameIndices.length > 0)
    {
      switch (animType)
      {
        case "framelabel":
          target.anim.addByFrameLabelIndices(anim.name, anim.prefix, anim.frameIndices, frameRate, looped, flipX, flipY);
        case "symbol":
          target.anim.addBySymbolIndices(anim.name, anim.prefix, anim.frameIndices, frameRate, looped, flipX, flipY);
      }
    }
    else
    {
      switch (animType)
      {
        case "framelabel":
          target.anim.addByFrameLabel(anim.name, anim.prefix, frameRate, looped, flipX, flipY);
        case "symbol":
          target.anim.addBySymbol(anim.name, anim.prefix, frameRate, looped, flipX, flipY);
      }
    }
  }

  /**
   * Properly adds multiple animations to a sprite based on the provided animation data.
   */
  public static function addAtlasAnimations(target:FlxSprite, animations:Array<AnimationData>):Void
  {
    for (anim in animations)
    {
      addAtlasAnimation(target, anim);
    }
  }

  /**
   * Properly adds multiple animations to a texture atlas sprite based on the provided animation data.
   */
  public static function addTextureAtlasAnimations(target:FunkinSprite, animations:Array<AnimationData>):Void
  {
    for (anim in animations)
    {
      addTextureAtlasAnimation(target, anim);
    }
  }

  /**
   * Combine two FlxFramesCollection objects into one.
   * @param a The first FlxFramesCollection
   * @param b The second FlxFramesCollection
   * @return FlxFramesCollection The combined FlxFramesCollection
   */
  public static function combineFramesCollections(a:FlxFramesCollection, b:FlxFramesCollection):FlxFramesCollection
  {
    @:nullSafety(Off)
    var result:FlxFramesCollection = new FlxFramesCollection(null, ATLAS, null);

    for (frame in a.frames)
    {
      result.pushFrame(frame);
    }
    for (frame in b.frames)
    {
      result.pushFrame(frame);
    }

    return result;
  }
}
