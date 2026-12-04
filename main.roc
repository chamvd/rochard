app [Context, program] {
	http: "https://github.com/roc-lang/http/releases/download/1.0.0/6ZUwqYhCS8PU9Mo6MF7oV82ET2o7KYb57CLKDq4cq4sS.tar.zst",
	pf: platform "https://github.com/roc-lang/basic-webserver/releases/download/0.22.0/BM2BUXA8mwbcoKPUfRV8cLtsUdnsSBPwjNLPRUJQAQ7Q.tar.zst",
	roc: "0.1.0",
}

import Server

Context : Server.Context

program = Server.program

import RW
import pf.Stdout

main! = |_args| {
	_ = RW.init!("demo", "0.1.0", "pipeline.txt", ".")?
	Stdout.line!("Pipeline OK")
}
