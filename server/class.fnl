(import-macros {: meth} :class-macros)

(local base-class {
       :init (meth [])
       :new (meth [...]
                  (local instance (setmetatable [] $))
                  (instance:init ...)
                  instance)
       :create (meth [object]
                     (setmetatable (or object {}) $))
       })

(tset base-class :__index base-class)

(fn class [parent body]
  (if (= body nil) (class base-class parent)
      (local heir (setmetatable {:super parent} parent))
      (tset heir :__index heir)
      heir))

(fn mixin [class mixin]
  (collect [k v (pairs mixin) &into class] k v))

{: class
 : mixin}
