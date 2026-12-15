# Using Alibaba Cloud OSS for Chat Images

URL images, pasted images, and uploaded images in chat can be uniformly stored in the user's own private Alibaba Cloud OSS Bucket:

- The database only stores metadata such as attachment ID, Bucket, objectKey, MIME, size, and hash
- When the UI or a multimodal model reads an image, the backend generates a short-lived signed GET URL
- OSS is disabled by default and does not affect text-only deployments on startup

## RAM Least Privilege

Create a RAM user dedicated exclusively to the TAgent application, and replace `your-bucket` and `chat-images` in the policy below with your actual Bucket and Object prefix:

```json
{
  "Version": "1",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "oss:PutObject",
        "oss:GetObject",
        "oss:DeleteObject"
      ],
      "Resource": [
        "acs:oss:*:*:your-bucket/chat-images/*"
      ]
    }
  ]
}
```

This policy does not allow listing Buckets, modifying Bucket configurations, modifying ACLs, or deleting Buckets.

## Environment Variables

The SDK reads credentials from the process environment. Do not write AccessKeys into YAML, SQL, Git, or frontend code:

```powershell
$env:OSS_ACCESS_KEY_ID = "Replace with RAM user AccessKey ID"
$env:OSS_ACCESS_KEY_SECRET = "Replace with RAM user AccessKey Secret"
$env:TAGENT_OSS_ENABLED = "true"
$env:TAGENT_OSS_REGION = "cn-beijing"
$env:TAGENT_OSS_ENDPOINT = "https://oss-cn-beijing.aliyuncs.com"
$env:TAGENT_OSS_BUCKET = "your-bucket"
$env:TAGENT_OSS_OBJECT_PREFIX = "chat-images"
$env:TAGENT_OSS_SIGNED_URL_TTL_SECONDS = "1800"
```

After setting these variables, restart IDEA, your terminal, and the application process. If launching from IDEA, you can also configure them under Environment variables in Run/Debug Configuration.

`TAGENT_OSS_MIGRATE_LEGACY_ON_STARTUP` is only for one-time migration of legacy database images and should normally remain `false`.
