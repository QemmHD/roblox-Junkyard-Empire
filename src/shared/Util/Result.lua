--!strict

export type Success<T> = {
	ok: true,
	value: T,
}

export type Failure = {
	ok: false,
	code: string,
	messageKey: string,
}

export type Result<T> = Success<T> | Failure

local Result = {}

function Result.ok<T>(value: T): Success<T>
	return {
		ok = true,
		value = value,
	}
end

function Result.err(code: string, messageKey: string): Failure
	return {
		ok = false,
		code = code,
		messageKey = messageKey,
	}
end

return table.freeze(Result)

