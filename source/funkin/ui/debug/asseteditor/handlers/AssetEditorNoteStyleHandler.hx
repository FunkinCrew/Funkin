package funkin.ui.debug.asseteditor.handlers;

#if FEATURE_ASSET_EDITOR
import flixel.FlxSprite;
import funkin.data.animation.AnimationData.UnnamedAnimationData;
import funkin.data.notestyle.NoteStyleData.NoteStyleAssetData;
import funkin.ui.debug.asseteditor.AssetEditorCharacterTexture;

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

    if (sprite.animation.exists(animationName)) sprite.animation.remove(animationName);

    if (indices.length > 0)
    {
      sprite.animation.addByIndices(animationName, prefix, indices, '', fps, looped);
    }
    else
    {
      sprite.animation.addByPrefix(animationName, prefix, fps, looped);
    }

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

  /**
   * Get the shared asset offsets for preview positioning.
   */
  public static function getAssetOffsets<T>(asset:NoteStyleAssetData<T>):Array<Float>
  {
    return asset.offsets ?? [0.0, 0.0];
  }

  /**
   * Stop the preview animation.
   */
  public static function stopPreview(sprite:FlxSprite):Void
  {
    if (sprite == null)
      return;

    sprite.animation.stop();
  }
}
#end
