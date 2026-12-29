package funkin.ui.debug.asseteditor.handlers;

#if FEATURE_ASSET_EDITOR
import flixel.FlxSprite;
import funkin.data.animation.AnimationData.UnnamedAnimationData;
import funkin.data.notestyle.NoteStyleData.NoteStyleAssetData;
import funkin.play.notes.Strumline;
import openfl.display.BlendMode;
import funkin.ui.debug.asseteditor.AssetEditorCharacterTexture;

/**
 * Helpers for rendering and updating NoteStyle previews in the Asset Editor.
 *
 * The effect update methods deliberately apply the difference between the old
 * and new offsets. Strumline creates splash/cover sprites using the offsets in
 * its NoteStyle, so applying a delta avoids adding the full offset twice.
 */
@:access(funkin.play.notes.Strumline)
class AssetEditorNoteStyleHandler
{
  /**
   * Apply a Sparrow texture and animation to a preview sprite.
   * Returns false if the texture or animation is invalid.
   */
  public static function applyAnimation<T>(sprite:FlxSprite, texture:AssetEditorCharacterTexture, asset:NoteStyleAssetData<T>, anim:UnnamedAnimationData):Bool
  {
    if (sprite == null || texture == null || asset == null || anim == null)
      return false;

    if (texture.type != SPARROW)
      return false;

    var prefix:String = anim.prefix ?? '';
    if (prefix.length == 0)
      return false;

    sprite.frames = texture.buildFrames();

    var indices:Array<Int> = anim.frameIndices ?? [];
    var fps:Int = anim.frameRate ?? 24;
    var looped:Bool = anim.looped ?? false;
    var animationName:String = 'preview';

    if (sprite.animation.exists(animationName))
      sprite.animation.remove(animationName);

    if (indices.length > 0)
      sprite.animation.addByIndices(animationName, prefix, indices, '', fps, looped);
    else
      sprite.animation.addByPrefix(animationName, prefix, fps, looped);

    if (!sprite.animation.exists(animationName))
      return false;

    sprite.animation.play(animationName, true);

    var scale:Float = asset.scale ?? 1.0;
    sprite.scale.set(scale, scale);
    sprite.flipX = anim.flipX ?? false;
    sprite.flipY = anim.flipY ?? false;
    sprite.alpha = asset.alpha ?? 1.0;
    sprite.antialiasing = !(asset.isPixel ?? false);
    sprite.updateHitbox();

    return true;
  }

  /** Get the shared asset offsets for preview positioning. */
  public static function getAssetOffsets<T>(asset:NoteStyleAssetData<T>):Array<Float>
  {
    return asset.offsets ?? [0.0, 0.0];
  }

  /**
   * Apply changed splash settings to splashes that are already visible.
   * New splashes will use the updated values after the preview NoteStyle is
   * rebuilt. oldOffsets/newOffsets are the NoteStyle asset's [x, y] offsets.
   */
  public static function updateSplashPreview(line:Strumline, oldOffsets:Array<Float>, newOffsets:Array<Float>, scale:Float, alpha:Float, blendName:String):Void
  {
    if (line == null)
      return;

    var oldX = oldOffsets != null && oldOffsets.length > 0 ? oldOffsets[0] : 0.0;
    var oldY = oldOffsets != null && oldOffsets.length > 1 ? oldOffsets[1] : 0.0;
    var newX = newOffsets != null && newOffsets.length > 0 ? newOffsets[0] : 0.0;
    var newY = newOffsets != null && newOffsets.length > 1 ? newOffsets[1] : 0.0;
    var deltaX = newX - oldX;
    var deltaY = newY - oldY;

    var blend:Null<BlendMode> = null;
    if (blendName != null && blendName.toUpperCase() != 'NONE' && blendName.toLowerCase() != 'normal')
    {
      @:privateAccess
      blend = BlendMode.fromString(blendName.toLowerCase().trim());
    }

    for (splash in line.noteSplashes.members)
    {
      if (splash == null)
        continue;

      splash.x += deltaX;
      splash.y += deltaY;
      splash.scale.set(scale, scale);
      splash.alpha = alpha;
      splash.blend = blend;
      splash.updateHitbox();
    }
  }

  /**
   * Apply changed hold-cover settings to covers that are already visible.
   * The offset delta is used for the same reason as updateSplashPreview().
   */
  public static function updateHoldCoverPreview(line:Strumline, oldOffsets:Array<Float>, newOffsets:Array<Float>, scale:Float):Void
  {
    if (line == null)
      return;

    var oldX = oldOffsets != null && oldOffsets.length > 0 ? oldOffsets[0] : 0.0;
    var oldY = oldOffsets != null && oldOffsets.length > 1 ? oldOffsets[1] : 0.0;
    var newX = newOffsets != null && newOffsets.length > 0 ? newOffsets[0] : 0.0;
    var newY = newOffsets != null && newOffsets.length > 1 ? newOffsets[1] : 0.0;
    var deltaX = newX - oldX;
    var deltaY = newY - oldY;

    for (cover in line.noteHoldCovers.members)
    {
      if (cover == null)
        continue;

      cover.x += deltaX;
      cover.y += deltaY;
      cover.scale.set(scale, scale);
      cover.updateHitbox();

      if (cover.glow != null)
        cover.glow.updateHitbox();
    }
  }

  /** Update the scale and spacing of the Strumline preview. */
  public static function updateStrumlinePreview(line:Strumline, scale:Float):Void
  {
    if (line == null)
      return;

    line.scale.set(scale, scale);
    line.setNoteSpacing(1);
  }

  /** Stop the preview animation. */
  public static function stopPreview(sprite:FlxSprite):Void
  {
    if (sprite == null)
      return;

    sprite.animation.stop();
  }
}
#end
