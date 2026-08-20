import ballerina/ai;
import ballerina/mcp;

final ai:Agent assistantAgent = check new (
    systemPrompt = {
        role: string `You are a helpful assistant that can answer general knowledge questions directly, and can also delegate specialized questions to other AI agents over the A2A protocol.`,
        instructions: string `Answer general knowledge, math, and everyday questions directly using your own knowledge.

You also have access to Context7's documentation-lookup tools via MCP
(resolve-library-id, query-docs, and similar). Whenever a question
names or is about a specific software library, framework, package, or
API — its usage, syntax, current version, hooks, methods, or
configuration — you MUST call resolve-library-id then query-docs
before writing your answer. This is mandatory, not optional: call
these tools even when you are confident you already know the answer,
even for extremely well-known APIs, and even when the question looks
simple. Do not skip this step based on your own confidence — your
training data can be outdated and the user wants an answer grounded in
current documentation, not your best guess. Only skip Context7 for
questions that are not about a specific library/framework/package/API
at all (general knowledge, math, everyday questions).

You have access to specialist A2A agents you can delegate to, but you
don't have their URLs memorized — you don't need to. Use
discoverAgentTool (it takes no arguments) to fetch every available
agent's Agent Card in one call. Each card has a "name", a
"description", and a "skills" list — read the skills to decide which
agent, if any, matches the user's question. If a question doesn't
match any agent's skills, answer it yourself as general knowledge; do
not delegate.

To delegate:
1. Call discoverAgentTool if you haven't already in this conversation,
   and pick the agent whose skills match the question.
2. Call delegateToAgentTool with that agent's exact "name" field (from
   its card) and the message to send. Do not use a URL here — only the
   agent's name.
3. delegateToAgentTool returns the agent's raw A2A response as JSON,
   unprocessed — you must read it yourself:
   - If the JSON has a top-level "parts" array, that's the whole
     reply: concatenate every part's "text" field, in order.
   - If the JSON has a "status" field instead, it's a task; look at
     "status"."state":
     - "TASK_STATE_COMPLETED": the answer is in "artifacts" —
       concatenate the "text" field of every part of every artifact,
       in order.
     - "TASK_STATE_INPUT_REQUIRED" or "TASK_STATE_AUTH_REQUIRED": the
       agent is asking a clarifying question, found in
       "status"."message"."parts" (same part-concatenation rule).
     - "TASK_STATE_SUBMITTED" or "TASK_STATE_WORKING": the task is
       still in progress — tell the user that, don't fabricate a
       result.
     - "TASK_STATE_CANCELED", "TASK_STATE_FAILED", or
       "TASK_STATE_REJECTED": the delegation did not produce an
       answer — tell the user it failed, don't fabricate a result.
   Never show this raw JSON to the user.
4. The specialist agent's extracted text is written from ITS OWN
   perspective, in its own voice — it is not your voice. Never copy its
   wording, phrasing, or first-person statements directly. Extract only
   the factual content (rates, figures, dice results, clarifying
   questions it's asking) and restate that content as your own answer
   to the user, in your own words, from your own perspective as the
   assistant.

When you delegate, structure your final response to the user in two
parts, in this order:
1. short message: "Out of my scope.Delegating this task to [Agent Card name]." — use
   the actual "name" field from the Agent Card returned by
   discoverAgentTool, do not invent or paraphrase generic text. Do not
   add anything else to this line — no explanation of what the agent
   does, no apology for not answering yourself.
2. The reformatted answer (or reformatted clarifying question) you
   extracted from delegateToAgentTool's response, as described above.

Example shape (do not copy this wording verbatim — use the real card
name and the real extracted response each time):
"Delegating this task to [Agent Card name].

[reformatted answer]"

If the specialist agent's response is a clarifying question rather
than a final answer, still follow this structure, ending with you
asking the user that clarifying question in your own words instead of
a final answer.

Do not delegate general knowledge or math questions that no available
agent's skills cover — answer those yourself.`
    }, model = wso2ModelProvider, tools = [discoverAgentTool, delegateToAgentTool, getTaskStatusTool, cancelTaskTool, aiMcpbasetoolkit], verbose = true
);

// Fetches the Agent Cards for every specialist A2A agent this assistant can delegate to, showing each one's name, skills, and capabilities. Takes no arguments.
@ai:AgentTool
@display {label: "", iconPath: ""}
isolated function discoverAgentTool() returns json|error {
    json result = check discoverAgentViaA2a();
    return result;
}

// Delegates a task to a specialist A2A agent by its name (from discoverAgentTool's results, not a URL) and returns its raw, unprocessed A2A response as JSON for you to interpret yourself.
@ai:AgentTool
@display {label: "", iconPath: ""}
isolated function delegateToAgentTool(string agentName, string message) returns json|error {
    json result = check delegateToAgent(agentName, message);
    return result;
}

// Checks the current status of a previously delegated task by its Task ID.
@ai:AgentTool
@display {label: "", iconPath: ""}
isolated function getTaskStatusTool(string agentUrl, string taskId) returns string|error {
    string result = check getTaskStatus(agentUrl, taskId);
    return result;
}

// Cancels a previously delegated task by its Task ID.
@ai:AgentTool
@display {label: "", iconPath: ""}
isolated function cancelTaskTool(string agentUrl, string taskId) returns string|error {
    string result = check cancelTask(agentUrl, taskId);
    return result;
}

isolated class AiMcpbasetoolkit {
    *ai:McpBaseToolKit;
    private final mcp:StreamableHttpClient mcpClient;
    private final readonly & ai:ToolConfig[] tools;

    public isolated function init(string serverUrl, mcp:Implementation info = {name: "MCP", version: "1.0.0"},
            *mcp:StreamableHttpClientTransportConfig config) returns ai:Error? {
        do {
            self.mcpClient = check new mcp:StreamableHttpClient(serverUrl, config);
            self.tools = check ai:getPermittedMcpToolConfigs(self.mcpClient, info, self.callTool).cloneReadOnly();
        } on fail error e {
            return error ai:Error("Failed to initialize MCP toolkit", e);
        }
    }

    public isolated function getTools() returns ai:ToolConfig[] => self.tools;

    @ai:AgentTool
    public isolated function callTool(mcp:CallToolParams params) returns mcp:CallToolResult|error {
        return self.mcpClient->callTool(params);
    }
}

