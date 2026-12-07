(define-module (packages greeting)
  #:use-module (forge dependency)
  #:use-module (forge package)
  #:use-module (forge version)
  #:export (packages))

(define packages
  (list
    (make-package
      "greeting"
      (string->version "1.0")
      "./sources/greeting"
      (list (make-dependency "greeting-data"
                             (version-exactly (string->version "1.0"))
                             'runtime))
      #:install '((executable "greeting.sh" "greeting"))
      #:layout '(("resources/message.txt"
                  (dependency "greeting-data" "share/greeting/message.txt"))))
    (make-package
      "greeting-data"
      (string->version "1.0")
      "./sources/greeting-data"
      '()
      #:install '((file "message.txt" "share/greeting/message.txt")))))
