package funkin.util.tools;

/**
 * A static extension which provides utility functions for Maps.
 *
 * For example, add `using funkin.util.tools.MapTools` then call `map.values()`.
 *
 * @see https://haxe.org/manual/lf-static-extension.html
 */
@:nullSafety
class MapTools
{
  /**
   * Append each element of the second map to the first map.
   * If a key exists in both, the second map's value will take precedence.
   *
   * @param map The map to append to.
   * @param elements The map of elements to append.
   */
  public static function append<K, T>(map:Map<K, T>, elements:Map<K, T>):Void
  {
    for (key => value in elements) map.set(key, value);
  }

  /**
   * Return the quantity of keys in the map.
   *
   * @param map The map to count keys from.
   * @return The number of keys in the map.
   */
  public static function size<K, T>(map:Null<Map<K, T>>):Int
  {
    if (map == null) return 0;
    return map.keys().array().length;
  }

  /**
   * Return a list of values from the map, as an array.
   *
   * @param map The map to extract values from.
   * @return An array containing all values in the map.
   */
  public static function values<K, T>(map:Null<Map<K, T>>):Array<T>
  {
    if (map == null) return [];
    return[for (i in map.iterator()) i];
  }

  /**
   * Create a shallow copy of the given map, to prevent modifying the original.
   *
   * @param map The map to clone.
   * @return A shallow copy of the map.
   */
  public static function clone<K, T>(map:Map<K, T>):Map<K, T>
  {
    return map.copy();
  }

  /**
   * Create a new map which is a combination of the two given maps.
   *
   * @param a The base map.
   * @param b The other map. The values from this take precedence.
   * @return The combined map.
   */
  public static function merge<K, T>(a:Map<K, T>, b:Map<K, T>):Map<K, T>
  {
    var result = a.copy();

    for (pair in b.keyValueIterator())
    {
      result.set(pair.key, pair.value);
    }

    return result;
  }

  /**
   * Create a new map with clones of all values from the given map, to prevent modifying the original.
   * NOTE: Requires the map values to implement `ICloneable`.
   *
   * @param map The map whose values should be cloned.
   * @return A new map containing cloned values.
   */
  public static function deepClone<K, T, U:ICloneable<T>>(map:Map<K, U>):Map<K, T>
  {
    var result:Map<K, T> = cast map.copy();
    result.clear();

    for (key => value in map)
    {
      if (value != null)
      {
        result.set(key, value.clone());
      }
    }

    return result;
  }

  /**
   * Return a list of keys from the map (as an array, rather than an iterator).
   * TODO: Rename this?
   *
   * @param map The map to extract keys from.
   * @return An array containing all keys in the map.
   */
  public static function keyValues<K, T>(map:Null<Map<K, T>>):Array<K>
  {
    if (map == null) return [];
    return map.keys().array();
  }
}
