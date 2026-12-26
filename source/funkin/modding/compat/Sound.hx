package funkin.modding.compat;

#if MOD_COMPAT
class Sound
{
  public static function cleanupSoundPath(path:String):String
  {
    return Paths.stripLibrary(path);
  }
}
#end
