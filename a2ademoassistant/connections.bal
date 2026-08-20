import ballerina/ai;

final ai:Wso2ModelProvider wso2ModelProvider = check ai:getDefaultModelProvider();
final AiMcpbasetoolkit aiMcpbasetoolkit = check new ("https://mcp.context7.com/mcp");
