import ballerinax/ai.anthropic;
import wso2/a2a_toolkit;

// The WSO2 default provider's bundled token (Config.toml's
// ballerina.ai.wso2ProviderConfig.accessToken) is expired, so this demo
// runs on a real model instead: Claude Haiku 4.5, via the same
// anthropicApiKey configurable pattern a2a-library-testing's demo servers
// already use.
configurable string anthropicApiKey = ?;
final anthropic:ModelProvider claudeModel = check new (anthropicApiKey, anthropic:CLAUDE_HAIKU_4_5);

final AiMcpbasetoolkit aiMcpbasetoolkit = check new ("https://mcp.context7.com/mcp");

// Replaces functions.bal/functionsOld.bal's hand-rolled discoverAgentTool/
// delegateToAgentTool/getTaskStatusTool/cancelTaskTool -- one line per agent
// here instead of ~250 lines of JSON-RPC glue against an a2a:JsonRpcClient
// the current ballerina/a2a (HTTP+JSON only) doesn't even have anymore.
//
// One A2aToolKit instance per agent now, not one instance holding a
// registry -- the same shape aiMcpbasetoolkit above already has for its
// one MCP server. See wso2/a2a_toolkit's README for why: A2A's tool
// surface is protocol-fixed, so each instance's tool names are qualified
// by its own agent's Card name to stay distinct in the flat `tools` array
// below -- which is also what lets a second real agent just be added here
// as another line, with no other file needing to change, once one exists.
//
// tripplanneragent/main.bal's own `agentPort` default (9096) is what this
// points at; the two placeholder ports (10000/11000) this replaced never
// actually matched any agent that runs in this workspace.
configurable int tripPlannerAgentPort = 9096;
final a2a_toolkit:A2aToolKit tripPlannerAgent =
    check new (string `http://localhost:${tripPlannerAgentPort}`);
