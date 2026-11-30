package com.lazeyka.app

import libXray.LibXray
import org.json.JSONObject

/** Thin wrapper over libXray's JSON Invoke API (apiVersion 3). */
object Core {
    private const val API_VERSION = 3

    /** Returns the decoded response: {"success": bool, "data": any, "error": string}. */
    fun invoke(method: String, payload: JSONObject = JSONObject()): JSONObject {
        val request = JSONObject()
            .put("apiVersion", API_VERSION)
            .put("method", method)
            .put("payload", payload)
        return JSONObject(LibXray.invoke(request.toString()))
    }

    /** Same as [invoke], but throws with libXray's error text on failure. */
    fun call(method: String, payload: JSONObject = JSONObject()): JSONObject {
        val response = invoke(method, payload)
        if (!response.optBoolean("success")) {
            throw IllegalStateException(response.optString("error").ifEmpty { "$method failed" })
        }
        return response
    }
}
