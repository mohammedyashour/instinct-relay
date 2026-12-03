package android.content;
public interface SharedPreferences { Editor edit(); String getString(String k,String d); boolean getBoolean(String k,boolean d); long getLong(String k,long d); java.util.Set<String> getStringSet(String k,java.util.Set<String> d); java.util.Map<String,?> getAll();
 interface Editor { Editor putString(String k,String v); Editor putLong(String k,long v); Editor putStringSet(String k,java.util.Set<String> v); Editor remove(String k); Editor clear(); void apply(); boolean commit(); } }
