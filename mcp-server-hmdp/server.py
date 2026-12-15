"""
Heima Dianping (hm-dianping) MCP Server
Built on FastMCP to integrate with the hm-dianping REST API.
Supports both stdio (local debugging) and Streamable HTTP (Docker deployment) transports.
"""
import os
from fastmcp import FastMCP
import httpx

mcp = FastMCP("hm-dianping")

# Configure backend URL via environment variable; points to the hm-dianping container in Docker deployments
BASE_URL = os.getenv("HMDP_API_URL", "http://localhost:8081")

# Global token, automatically saved after login
_token: str | None = None


def _headers() -> dict:
    """Request headers with authorization token"""
    h = {"Content-Type": "application/json"}
    if _token:
        h["authorization"] = _token
    return h


def _request(method: str, path: str, **kwargs) -> dict:
    """Unified request wrapper with error handling"""
    try:
        resp = httpx.request(method, f"{BASE_URL}{path}", headers=_headers(), timeout=10, **kwargs)
        resp.raise_for_status()
        return resp.json()
    except httpx.ConnectError:
        return {"success": False, "errorMsg": f"Unable to connect to hm-dianping service ({BASE_URL}); please ensure the service is running"}
    except httpx.TimeoutException:
        return {"success": False, "errorMsg": "Request timed out"}
    except Exception as e:
        return {"success": False, "errorMsg": f"Request error: {e}"}


def _get(path: str, params: dict | None = None) -> dict:
    """GET request wrapper"""
    return _request("GET", path, params=params)


def _post(path: str, json_data: dict | None = None) -> dict:
    """POST request wrapper"""
    return _request("POST", path, json=json_data)


def _put(path: str) -> dict:
    """PUT request wrapper"""
    return _request("PUT", path)


# ============================================================
# User-related tools
# ============================================================

@mcp.tool()
def send_code(phone: str) -> str:
    """Send a phone verification code (in dev mode, the code is printed in the server logs)"""
    result = _post(f"/user/code?phone={phone}")
    if result.get("success"):
        return "Verification code sent successfully. Check the server logs to retrieve the code."
    return f"Failed to send verification code: {result.get('errorMsg')}"


@mcp.tool()
def login(phone: str, code: str) -> str:
    """Log in with phone number and verification code; the token is saved automatically on success"""
    global _token
    result = _post("/user/login", {"phone": phone, "code": code})
    if result.get("success"):
        _token = result["data"]
        return "Login successful! Token saved."
    return f"Login failed: {result.get('errorMsg')}"


@mcp.tool()
def get_current_user() -> str:
    """Get information for the currently logged-in user"""
    result = _get("/user/me")
    if result.get("success"):
        user = result["data"]
        return f"User ID: {user['id']}, Nickname: {user.get('nickName', 'N/A')}"
    return f"Failed to get user info (may not be logged in): {result.get('errorMsg')}"


@mcp.tool()
def daily_sign() -> str:
    """Daily check-in"""
    result = _post("/user/sign")
    if result.get("success"):
        return "Check-in successful!"
    return f"Check-in failed: {result.get('errorMsg')}"


# ============================================================
# Blog/review-related tools
# ============================================================

@mcp.tool()
def publish_blog(shop_id: int, title: str, content: str, images: str = "") -> str:
    """Publish a shop review blog post. images is a comma-separated list of image paths (optional)."""
    blog_data = {
        "shopId": shop_id,
        "title": title,
        "content": content,
        "images": images,
    }
    result = _post("/blog", blog_data)
    if result.get("success"):
        return f"Published successfully! Blog ID: {result['data']}"
    return f"Publish failed: {result.get('errorMsg')}"


@mcp.tool()
def get_hot_blogs(page: int = 1) -> str:
    """Get the list of trending shop review blogs"""
    result = _get("/blog/hot", {"current": page})
    if not result.get("success"):
        return f"Failed to get hot blogs: {result.get('errorMsg')}"
    blogs = result["data"]
    if not blogs:
        return "No hot blogs found"
    lines = []
    for b in blogs:
        lines.append(f"[ID:{b['id']}] {b.get('title', 'Untitled')} | Likes:{b.get('liked', 0)} | Shop ID:{b.get('shopId')}")
    return "\n".join(lines)


@mcp.tool()
def get_blog_detail(blog_id: int) -> str:
    """Get blog details"""
    result = _get(f"/blog/{blog_id}")
    if not result.get("success"):
        return f"Failed to get blog details: {result.get('errorMsg')}"
    b = result["data"]
    return (
        f"Title: {b.get('title')}\n"
        f"Content: {b.get('content')}\n"
        f"Images: {b.get('images', 'None')}\n"
        f"Likes: {b.get('liked', 0)}\n"
        f"Comments: {b.get('comments', 0)}\n"
        f"Shop ID: {b.get('shopId')}\n"
        f"Author ID: {b.get('userId')}"
    )


@mcp.tool()
def like_blog(blog_id: int) -> str:
    """Like or unlike a blog post (toggle)"""
    result = _put(f"/blog/like/{blog_id}")
    if result.get("success"):
        return "Success"
    return f"Operation failed: {result.get('errorMsg')}"


@mcp.tool()
def get_my_blogs(page: int = 1) -> str:
    """Get the list of blogs published by the currently logged-in user"""
    result = _get("/blog/of/me", {"current": page})
    if not result.get("success"):
        return f"Failed to get blogs: {result.get('errorMsg')}"
    blogs = result["data"]
    if not blogs:
        return "You haven't published any blogs yet"
    lines = []
    for b in blogs:
        lines.append(f"[ID:{b['id']}] {b.get('title', 'Untitled')} | Likes:{b.get('liked', 0)}")
    return "\n".join(lines)


# ============================================================
# Shop-related tools
# ============================================================

@mcp.tool()
def get_shop_types() -> str:
    """Get all shop categories (e.g., Food, KTV, Beauty & Hair)"""
    result = _get("/shop-type/list")
    if not result.get("success"):
        return f"Failed to get shop categories: {result.get('errorMsg')}"
    types = result["data"]
    lines = []
    for t in types:
        lines.append(f"[ID:{t['id']}] {t['name']}")
    return "\n".join(lines)


@mcp.tool()
def search_shops(keyword: str, page: int = 1) -> str:
    """Search shops by keyword"""
    result = _get("/shop/of/name", {"name": keyword, "current": page})
    if not result.get("success"):
        return f"Search failed: {result.get('errorMsg')}"
    shops = result["data"]
    if not shops:
        return f"No shops found matching '{keyword}'"
    lines = []
    for s in shops:
        price = s.get("avgPrice", 0)
        price_str = f"¥{price / 100:.0f}" if price else "Unknown"
        lines.append(
            f"[ID:{s['id']}] {s['name']} | Rating:{s.get('score', 0) / 10:.1f} | "
            f"Avg Price:{price_str} | Address:{s.get('address', 'N/A')}"
        )
    return "\n".join(lines)


@mcp.tool()
def get_shops_by_type(type_id: int, page: int = 1) -> str:
    """Query shop list by category. Obtain type_id via get_shop_types."""
    result = _get("/shop/of/type", {"typeId": type_id, "current": page})
    if not result.get("success"):
        return f"Query failed: {result.get('errorMsg')}"
    shops = result["data"]
    if not shops:
        return "No shops found under this category"
    lines = []
    for s in shops:
        price = s.get("avgPrice", 0)
        price_str = f"¥{price / 100:.0f}" if price else "Unknown"
        lines.append(
            f"[ID:{s['id']}] {s['name']} | Rating:{s.get('score', 0) / 10:.1f} | "
            f"Avg Price:{price_str} | Address:{s.get('address', 'N/A')}"
        )
    return "\n".join(lines)


@mcp.tool()
def get_shop_detail(shop_id: int) -> str:
    """Get shop details"""
    result = _get(f"/shop/{shop_id}")
    if not result.get("success"):
        return f"Failed to get shop details: {result.get('errorMsg')}"
    s = result["data"]
    price = s.get("avgPrice", 0)
    price_str = f"¥{price / 100:.0f}" if price else "Unknown"
    return (
        f"Name: {s.get('name')}\n"
        f"Rating: {s.get('score', 0) / 10:.1f}\n"
        f"Avg Price: {price_str}\n"
        f"Sold: {s.get('sold', 0)}\n"
        f"Comments: {s.get('comments', 0)}\n"
        f"Address: {s.get('address', 'N/A')}\n"
        f"Opening Hours: {s.get('openHours', 'N/A')}\n"
        f"Images: {s.get('images', 'None')}"
    )


# ============================================================
# Voucher-related tools
# ============================================================

@mcp.tool()
def get_shop_vouchers(shop_id: int) -> str:
    """View the list of vouchers for the specified shop"""
    result = _get(f"/voucher/list/{shop_id}")
    if not result.get("success"):
        return f"Failed to get vouchers: {result.get('errorMsg')}"
    vouchers = result["data"]
    if not vouchers:
        return "No vouchers available for this shop"
    lines = []
    for v in vouchers:
        pay = v.get("payValue", 0)
        actual = v.get("actualValue", 0)
        vtype = "Flash Sale Voucher" if v.get("type") == 1 else "Regular Voucher"
        lines.append(
            f"[ID:{v['id']}] {v.get('title', 'N/A')} ({vtype}) | "
            f"Pay:¥{pay / 100:.0f} Value:¥{actual / 100:.0f}"
        )
        if v.get("type") == 1 and v.get("stock") is not None:
            lines[-1] += f" | Stock:{v['stock']}"
    return "\n".join(lines)


# ============================================================
# Entrypoint: choose transport based on environment variable
# MCP_TRANSPORT=stdio           -> Local development (default)
# MCP_TRANSPORT=sse             -> Docker deployment (agent project compatible)
# MCP_TRANSPORT=streamable-http -> Docker deployment (latest protocol)
# ============================================================

if __name__ == "__main__":
    transport = os.getenv("MCP_TRANSPORT", "stdio")
    host = os.getenv("MCP_HOST", "0.0.0.0")
    port = int(os.getenv("MCP_PORT", "9000"))

    if transport == "sse":
        mcp.run(transport="sse", host=host, port=port)
    elif transport == "streamable-http":
        mcp.run(transport="streamable-http", host=host, port=port)
    else:
        mcp.run(transport="stdio")
