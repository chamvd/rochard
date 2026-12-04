import pf.File
import pf.Cmd
import pf.OsStr
import pf.Stdout

RW :: [].{
	init! = |project, version, path, workspace| {
		reader = File.open_reader!(path)?
		context = { project, version, workspace }
		run!(Target, context, reader)
	}
}

run! = |state, context, reader| {
	match state {
		Finished => Ok(context)
		_ => {
			ns = next_state!(state, context, reader)?
			run!(ns, context, reader)
		}
	}
}

next_state! = |state, context, reader| {
	match state {
		Target => {
			bytes = reader.read_line!()?
			line = Str.from_utf8(bytes) ? |err| InvalidLineUtf8(err)
			words = line.trim().split_on(":")

			match words {
				["target", project] =>
					if project.trim() == context.project {
						Ok(Job)
					} else {
						Err(WrongProject(project.trim()))
					}
				_ => Err(ExpectedTarget(line))
			}
		}
		Job => {
			bytes = reader.read_line!()?
			line = Str.from_utf8(bytes) ? |err| InvalidLineUtf8(err)
			start_job!(line)
		}
		Step => {
			bytes = reader.read_line!()?

			if bytes.is_empty() {
				return Ok(Finished)
			}

			line = Str.from_utf8(bytes) ? |err| InvalidLineUtf8(err)
			clean_line = line.trim()

			if clean_line.is_empty() {
				Ok(Step)
			} else if clean_line.starts_with("-") {
				execute_step!(clean_line.drop_prefix("-").trim(), context.workspace)?
				Ok(Step)
			} else {
				start_job!(clean_line)
			}
		}
		Finished => Ok(Finished)
	}
}

start_job! = |line| {
	match line.trim().split_on(":") {
		["job", name] => {
			Stdout.line!("[JOB] Starting: ${name.trim()}")?
			Ok(Step)
		}

		_ => Err(Malformed)
	}
}

execute_step! = |command, workspace| {
	words = command.split_on(" ").drop_if(|word| word.is_empty())
	match words {
		[program, .. as args] => {
			cmd =
				Cmd.new(OsStr.from_str(program))
					.args(args.map(OsStr.from_str))
					.with_working_dir(workspace)

			Cmd.exec_cmd!(cmd).map_err(|err| CommandFailed(command, err))
		}
		_ => Err(Malformed)
	}
}

module_name = "File module"
