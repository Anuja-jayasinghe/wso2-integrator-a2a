import ballerina/a2a as a2a;
import ballerina/http;
import ballerina/uuid;


# One entry in the fixed registry of A2A agents this assistant can
# delegate to. discoverAgentViaA2a resolves every entry's card;
# delegateToAgent looks an agent up by name from this same list.
type KnownAgent record {|
    string name;
    string url;
|};

final KnownAgent[] & readonly knownAgents = [
    {name: "Currency Agent", url: "http://localhost:10000"},
    {name: "Dice Agent", url: "http://localhost:11000"}
];


isolated function discoverAgentViaA2a() returns json|error {
    json[] cards = [];
    foreach KnownAgent knownAgent in knownAgents {
        a2a:AgentCard|error card = a2a:resolveAgentCard(knownAgent.url, {httpVersion: http:HTTP_1_1});
        if card is a2a:AgentCard {
            cards.push(card);
        } else {
            cards.push({
                "registeredName": knownAgent.name,
                "url": knownAgent.url,
                "error": "Failed to fetch this agent's card: " + card.message()
            });
        }
    }
    return cards;
}

isolated function delegateToAgent(string agentName, string message) returns json|error {
    string? agentUrl = ();
    foreach KnownAgent knownAgent in knownAgents {
        if knownAgent.name == agentName {
            agentUrl = knownAgent.url;
        }
    }
    if agentUrl is () {
        return error("Unknown agent: " + agentName);
    }

    a2a:JsonRpcClient agentClient = check new (agentUrl, {httpVersion: http:HTTP_1_1});

    a2a:Message outboundMessage = {
        messageId: uuid:createType4AsString(),
        role: a2a:ROLE_USER,
        parts: [{text: message}]
    };

    a2a:Task|a2a:Message result = check agentClient->sendMessage(outboundMessage);
    return result;
}

// extractTextFromA2aResult/extractPartsTextA2a are no longer called now
// that delegateToAgent hands the raw Task|Message response straight to the
// LLM (see agents.bal's instructions for how the LLM is told to read it).
// Left in place, commented out, rather than deleted.
//
// isolated function extractTextFromA2aResult(a2a:Task|a2a:Message result) returns string|error {
//     if result is a2a:Task {
//         a2a:TaskStatus status = result.status;
//         a2a:Artifact[] artifacts = result.artifacts;
//         match status.state {
//             a2a:TASK_STATE_COMPLETED => {
//                 if artifacts.length() == 0 {
//                     return error("Completed task has no artifacts");
//                 }
//                 string combined = "";
//                 foreach a2a:Artifact artifact in artifacts {
//                     combined += check extractPartsTextA2a(artifact.parts);
//                 }
//                 return combined;
//             }
//             a2a:TASK_STATE_INPUT_REQUIRED|a2a:TASK_STATE_AUTH_REQUIRED => {
//                 a2a:Message? statusMessage = status?.message;
//                 if statusMessage is a2a:Message {
//                     return extractPartsTextA2a(statusMessage.parts);
//                 } else {
//                     return error("Task requires input but no clarifying message was provided");
//                 }
//             }
//             a2a:TASK_STATE_SUBMITTED|a2a:TASK_STATE_WORKING => {
//                 return "Task is currently in progress (state: " + status.state.toString() + ").";
//             }
//             a2a:TASK_STATE_CANCELED => {
//                 return "Task was canceled.";
//             }
//             a2a:TASK_STATE_FAILED|a2a:TASK_STATE_REJECTED => {
//                 return error("Task ended in state: " + status.state.toString());
//             }
//             _ => {
//                 return error("Unhandled task state: " + status.state.toString());
//             }
//         }
//     } else if result is a2a:Message {
//         return extractPartsTextA2a(result.parts);
//     } else {
//         return error("Unexpected sendMessage result type");
//     }
// }
//
// isolated function extractPartsTextA2a(a2a:Part[] parts) returns string|error {
//     string text = "";
//     foreach a2a:Part part in parts {
//         string? partText = part?.text;
//         if partText is string {
//             text += partText;
//         }
//     }
//     return text;
// }
