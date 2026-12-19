package funkin.modding.compat;

#if MOD_COMPAT
class AnimateAtlas
{
  public static function needsBackwardsCompat(path:String):Bool
  {
    return !path.startsWith('assets/gameplay/') && !path.contains('assets/ui/');
  }
}
#end
