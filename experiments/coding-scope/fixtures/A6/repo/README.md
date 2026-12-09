# directory service

Other services import `UserService` from `service.py` and call `create_user`, `get_user` and `deactivate_user`.
`audit.py` writes one JSON line per event. The reporting job reads the `user_id` key of those lines.
