import ballerina/http;
import ballerina/uuid;

isolated function normalizeAgentUrl(string agentUrl) returns string {
    if agentUrl.endsWith("/") {
        return agentUrl.substring(0, agentUrl.length() - 1);
    }
    return agentUrl;
}

// Shared JSON-RPC 2.0 call: builds the envelope, posts it, unwraps result/error.
isolated function callAgentRpc(string agentUrl, string method, json params) returns json|error {
    http:Client agentClient = check new (normalizeAgentUrl(agentUrl));

    string requestId = uuid:createType4AsString();
    json requestPayload = {
        jsonrpc: "2.0",
        id: requestId,
        method: method,
        params: params
    };

    http:Response rpcResponse = check agentClient->post("/", requestPayload);
    json responseBody = check rpcResponse.getJsonPayload();

    map<json> responseMap = check responseBody.cloneWithType();
    json errorField = responseMap["error"];
    if errorField != () {
        return error("Agent returned an error: " + errorField.toString());
    }

    json resultField = responseMap["result"];
    if resultField == () {
        return error("Agent response has no result field");
    }
    return resultField;
}

isolated function discoverAgent(string agentUrl) returns json|error {
    http:Client agentClient = check new (normalizeAgentUrl(agentUrl));
    http:Response agentResponse = check agentClient->get("/.well-known/agent-card.json");
    json agentCard = check agentResponse.getJsonPayload();
    return agentCard;
}

isolated function sendMessageToAgent(string agentUrl, string message) returns string|error {
    string messageId = uuid:createType4AsString();
    json params = {
        message: {
            role: "user",
            kind: "message",
            messageId: messageId,
            parts: [{kind: "text", text: message}]
        }
    };

    json resultField = check callAgentRpc(agentUrl, "message/send", params);
    string answerText = check extractTextFromResult(resultField);
    return answerText;
}

isolated function getTaskStatus(string agentUrl, string taskId) returns string|error {
    json params = {id: taskId};
    json resultField = check callAgentRpc(agentUrl, "tasks/get", params);
    return extractTextFromResult(resultField);
}

isolated function cancelTask(string agentUrl, string taskId) returns string|error {
    json params = {id: taskId};
    json resultField = check callAgentRpc(agentUrl, "tasks/cancel", params);
    return extractTextFromResult(resultField);
}

isolated function extractTextFromResult(json resultField) returns string|error {
    map<json> resultMap = check resultField.cloneWithType();
    json kindField = resultMap["kind"];

    if kindField == "message" {
        return extractPartsText(resultMap["parts"]);
    }

    if kindField != "task" {
        return error("Unexpected result kind: " + kindField.toString());
    }

    map<json> statusMap = check resultMap["status"].cloneWithType();
    string state = check statusMap["state"];

    if state == "completed" {
        json artifactsField = resultMap["artifacts"];
        if artifactsField == () {
            return error("Completed task has no artifacts");
        }
        json[] artifacts = check artifactsField.cloneWithType();
        string combined = "";
        foreach json artifact in artifacts {
            map<json> artifactMap = check artifact.cloneWithType();
            combined += check extractPartsText(artifactMap["parts"]);
        }
        return combined;
    }

    if state == "input-required" || state == "auth-required" {
        json statusMessageField = statusMap["message"];
        if statusMessageField == () {
            return error("Task requires input but no clarifying message was provided");
        }
        map<json> statusMessageMap = check statusMessageField.cloneWithType();
        return extractPartsText(statusMessageMap["parts"]);
    }

    if state == "submitted" || state == "working" {
        return "Task is currently in progress (state: " + state + ").";
    }

    if state == "canceled" {
        return "Task was canceled.";
    }

    if state == "failed" || state == "rejected" {
        return error("Task ended in state: " + state);
    }

    return error("Unhandled task state: " + state);
}

isolated function extractPartsText(json partsField) returns string|error {
    if partsField == () {
        return error("No parts field present");
    }
    json[] parts = check partsField.cloneWithType();
    string text = "";
    foreach json part in parts {
        map<json> partMap = check part.cloneWithType();
        if partMap["kind"] == "text" {
            text += partMap["text"].toString();
        }
    }
    return text;
}
