from abc import ABC, abstractmethod
from typing import Dict, Any, List

class MCPToolProvider(ABC):
    @abstractmethod
    def get_tool_definitions(self) -> List[Dict[str, Any]]:
        pass

    @abstractmethod
    async def execute_tool(self, tool_name: str, arguments: Dict[str, Any]) -> Any:
        pass

class DatabaseMCPTool(MCPToolProvider):
    def get_tool_definitions(self) -> List[Dict[str, Any]]:
        return [{
            "name": "fetch_user_account",
            "description": "Fetch user account profile and balance",
            "inputSchema": {
                "type": "object",
                "properties": {
                    "account_id": {"type": "string"}
                },
                "required": ["account_id"]
            }
        }]

    async def execute_tool(self, tool_name: str, arguments: Dict[str, Any]) -> Any:
        if tool_name == "fetch_user_account":
            account_id = arguments.get("account_id")
            return {"account_id": account_id, "balance": ",450.00", "status": "Active"}
        raise ValueError(f"Unknown MCP tool: {tool_name}")
