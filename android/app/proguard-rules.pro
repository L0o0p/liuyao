# shared_preferences_android (2.5.x) invokes Kotlin classes directly from Dart via JNI (jnigen),
# without bundling consumer ProGuard rules. Keep all plugin classes and signatures intact.
-keep class io.flutter.plugins.sharedpreferences.** { *; }

# package:jni (lib/src/kotlin.dart) and jnigen bindings look up these Kotlin stdlib/coroutine
# classes, fields, and method parameter descriptors by exact name at runtime.
-keep class kotlin.Unit { *; }
-keep class kotlin.Result { *; }
-keep class kotlin.Result$Failure { *; }
-keep interface kotlin.coroutines.Continuation { *; }
-keep class kotlin.coroutines.intrinsics.CoroutineSingletons { *; }
-keep class kotlin.coroutines.intrinsics.IntrinsicsKt { *; }
-keep interface kotlin.enums.EnumEntries { *; }
-keep class kotlin.jvm.internal.DefaultConstructorMarker { *; }
