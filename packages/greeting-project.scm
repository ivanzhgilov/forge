(define-module (packages greeting-project)
  #:use-module (forge dependency)
  #:use-module (forge package)
  #:use-module (forge version)
  #:export (packages))

(define packages
  (list
    (make-package
      "greeting-project"
      (string->version "1.0")
      "./packages/greeting.scm"
      (list (make-dependency "greeting" (any-version) 'build)
            (make-dependency "greeting-data" (any-version) 'build))
      #:source-file-name "greeting.scm"
      #:build-commands
      '(("sh" "-ec"
         "cp -- \"$FORGE_BUILD_INPUT_1/bin/greeting\" greeting.sh
         cp -- \"$FORGE_BUILD_INPUT_2/share/greeting/message.txt\" message.txt"))
         #:install '((file "greeting.scm" "share/forge-demo/packages/greeting.scm")
                     (file "greeting.sh" "share/forge-demo/sources/greeting/greeting.sh")
                     (file "message.txt" "share/forge-demo/sources/greeting-data/message.txt")))))
