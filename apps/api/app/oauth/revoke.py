"""RFC 7009 form adapter. Credentials never enter a log or a response."""

from fastapi import APIRouter, Depends, Request, Response
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import get_db
from app.oauth.errors import oauth_error_json
from app.oauth.token import _field
from app.services import oauth

router = APIRouter(prefix="/oauth", tags=["oauth"])


@router.post("/revoke")
async def revoke(
    request: Request, db: AsyncSession = Depends(get_db, scope="function")
) -> Response:
    form = await request.form()
    try:
        await oauth.revoke(db, token=_field(form, "token"), client_id=_field(form, "client_id"))
    except oauth.OAuthError as exc:
        return oauth_error_json(exc)
    return Response(status_code=200, headers={"Cache-Control": "no-store"})
