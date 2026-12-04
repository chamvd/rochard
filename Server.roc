import pf.Server as Ws
import pf.Env
import pf.Sleep
import pf.Stdout
import http.Response

Server :: {}. {
	Context : { readiness : Ws.Readiness }

	program = { init!, respond!, shutdown! }

	init! : () => Try({ config : Ws.Config, context : Context }, [Exit(I64)])
	init! = || {
		readiness = Ws.Readiness.create!(NotReady) ? |_| Exit(1)
		mode =
			match Env.var_str!("HEALTH_CONFIG") {
				Ok(value) => value
				_ => "valid"
			}
		native_routes =
			match mode {
				"duplicate" => {
					files: [],
					liveness: [Ws.liveness_route("/health")],
					readiness: [Ws.readiness_route({ at: "/health", readiness })],
				}
				"invalid" => {
					files: [],
					liveness: [Ws.liveness_route("/live?details=true")],
					readiness: [],
				}
				_ => {
					files: [],
					liveness: [Ws.liveness_route("/live")],
					readiness: [Ws.readiness_route({ at: "/ready", readiness })],
				}
			}
		config =
			Ws.default_config
				.with_limits({
					max_connections: 16,
					max_handlers: 1,
					max_queued_handlers: 1,
				})
				.with_native_routes(native_routes)
		Ok({
			config,
			context: {
				readiness: readiness,
			},
		})
	}

	respond! : Ws.Request, Context => Try(Ws.Outcome, [ServerErr(Str)])
	respond! = |request, context|
		match request.target() {
			Resource({ raw_path: "/check", .. }) => {
				Ok(text_response(200, "up"))
			}
			Resource({ raw_path: "/set-ready", .. }) => {
				context.readiness.set!(Ready)
					? |err| ServerErr("Failed to become ready: ${Str.inspect(err)}")
				Ok(text_response(200, "ready"))
			}
			Resource({ raw_path: "/set-not-ready", .. }) => {
				context.readiness.set!(NotReady)
					? |err| ServerErr("Failed to become not ready: ${Str.inspect(err)}")
				Ok(text_response(200, "not ready"))
			}
			Resource({ raw_path: "/webhook", raw_query: Present(query), .. }) => {
				params = query.split_on("&")

				match params {
					[a, b] => {
						name_parts = a.split_on("=")
						version_parts = b.split_on("=")

						match { name_parts, version_parts } {
						{
							name_parts: ["name", name],
							version_parts: ["version", version],
						} =>
							Ok(text_response(
								200,
								"received ${name} and ${version}",
							))

						_ =>
							Ok(text_response(400, "wrong parameter names"))
					}
					}

					_ => Ok(text_response(400, "wrong params"))
				}
			}
			Resource({ raw_path: "/slow", .. }) => {
				Sleep.millis!(750)
				Ok(text_response(200, "slow response"))
			}
			Resource({ raw_path: "/stop", .. }) =>
				Ok(Ws.stop_after(Response.from_status(200).with_body(Str.to_utf8("stopping"))))
			_ => Ok(text_response(404, "not found"))
		}

	shutdown! : Ws.ShutdownReason, Context => Try({}, [Exit(I64)])
	shutdown! = |_reason, context| {
		result = context.readiness.set!(Ready)
		Stdout.line!("server shutdown: ${Str.inspect(result)}") ?? {}
		Ok({})
	}

	text_response = |status, body|
		Ws.respond(
			Response.from_status(status)
				.with_headers([{ name: "Content-Type", value: "text/plain; charset=utf-8" }])
				.with_body(Str.to_utf8(body)),
		)
}