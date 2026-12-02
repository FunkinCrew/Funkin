package funkin.ui.transition.progress;

import funkin.assets.FunkinAssetCache;
import funkin.assets.Paths;
import funkin.data.loading.LoadingCharacterData;
import funkin.graphics.FunkinSprite;
import funkin.util.assets.FlxAnimationUtil;

/**
 * The character sprite that appears in the loading screen.
 *
 * TODO: Consolidate this with `ModMenuCharacter`, and `CharSelectCharacter`!
 * They all share similar functionality which can be reduced.
 * - Abnormal
 */
// @:nullSafety
class FunkinLoadingCharacter extends FunkinSprite
{
  /**
   * The default animation this character plays.
   */
  public static final DEFAULT_ANIMATION:String = 'idle';

  /**
   * The default animation prefix this character uses.
   */
  public static final DEFAULT_ANIMATION_PREFIX:String = 'run';

  /**
   * If the render type is an Adobe Animate Texture Atlas and no atlas settings are provided, use these.
   */
  public static final DEFAULT_ATLAS_SETTINGS = {
    swfMode: true,
    cacheOnLoad: false,
    filterQuality: 1,
    applyStageMatrix: false,
    useRenderTexture: false,
    postStageMatrixApply: false
  };

  var data:Null<LoadingCharacterData> = null;
  var offsets:Array<Float> = [0, 0];

  public function new()
  {
    super();
  }

  /**
   * Loads the specified character from a parsed data structure.
   * @param newData The new character data to load.
   * @param graphicPath The path to the character's graphic.
   * @param modId The ID of the mod that this character belongs to.
   */
  public function loadCharacter(newData:LoadingCharacterData, graphicPath:String, modId:String):Void
  {
    data = newData;

    visible = false;
    var onAtlasLoaded:Void->Void = () ->
    {
      if (this.graphic == null)
      {
        switch (data.renderType)
        {
          case 'animateatlas':
            var animateAtlasBuilder:AnimateAtlasAssetPathBuilder = Paths.animateAtlas(graphicPath);
            for (path in animateAtlasBuilder.image())
            {
              FunkinAssetCache.instance.permaCacheFlxGraphic(path.id, this.graphic);
            }
          default:
            FunkinAssetCache.instance.permaCacheFlxGraphic(graphicPath, this.graphic);
        }
      }
      scale.set(data.scale, data.scale);
      updateHitbox();
      visible = true;

      this.setPosition(FlxG.width - (this.width + data.offsets[0]), FlxG.height - (this.height + data.offsets[1]));

      // Apply animation depending on the render type.
      switch (data.renderType)
      {
        case 'animateatlas':
          FlxAnimationUtil.addTextureAtlasAnimation(this, {
            name: DEFAULT_ANIMATION,
            prefix: DEFAULT_ANIMATION_PREFIX,
            looped: true,
          });
        default:
          FlxAnimationUtil.addAtlasAnimation(this, {
            name: DEFAULT_ANIMATION,
            prefix: DEFAULT_ANIMATION_PREFIX,
            looped: true,
          });
      }
      this.animation.play(DEFAULT_ANIMATION);
    }

    var onLoadError:Dynamic->Void = (error:Dynamic) ->
    {
      trace(' FUNKIN LOADING CHARACTER '.bold().bg_orange() + ' Failed to load $graphicPath from mod $modId: ${Std.string(error)}');
      loadSparrow('ui/loading/characters/bf/bf', '');
      onAtlasLoaded();
    }

    #if html5
    loadAtlasAsync(graphicPath, data.renderType, getAtlasSettings(), modId).onComplete((_sprite:FunkinSprite) -> onAtlasLoaded()).onError(onLoadError);
    #else
    try
    {
      switch (data.renderType)
      {
        case 'animateatlas':
          loadTextureAtlas(graphicPath, null, getAtlasSettings(), modId);
        case 'packer':
          loadPacker(graphicPath, modId);
        default:
          loadSparrow(graphicPath, modId);
      }
      onAtlasLoaded();
    }
    catch (error:Dynamic)
    {
      onLoadError(error);
    }
    #end
  }

  /**
   * Get the configuration for the texture atlas.
   * @return The configuration for the texture atlas.
   */
  public function getAtlasSettings():AtlasSpriteSettings
  {
    return cast data.atlasSettings ?? DEFAULT_ATLAS_SETTINGS;
  }
}
