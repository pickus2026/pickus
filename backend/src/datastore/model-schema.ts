// Generated from prisma/schema.prisma. Run npm run db:generate-dynamo after schema changes.
import type { Prisma } from "@prisma/client";
export const datastoreModels = [
  {
    "name": "LegalDocument",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "id",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "content",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "visible",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "Boolean",
        "nativeType": null,
        "default": true,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "updatedAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": true
      }
    ],
    "primaryKey": null,
    "uniqueFields": [],
    "uniqueIndexes": [],
    "isGenerated": false
  },
  {
    "name": "SplashVideo",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "id",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": {
          "name": "uuid",
          "args": [
            4
          ]
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "url",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "storagePath",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "bytes",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Int",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "createdAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "DateTime",
        "nativeType": null,
        "default": {
          "name": "now",
          "args": []
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "configs",
        "kind": "object",
        "isList": true,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "AppSplash",
        "nativeType": null,
        "relationName": "AppSplashToSplashVideo",
        "relationFromFields": [],
        "relationToFields": [],
        "isGenerated": false,
        "isUpdatedAt": false
      }
    ],
    "primaryKey": null,
    "uniqueFields": [],
    "uniqueIndexes": [],
    "isGenerated": false
  },
  {
    "name": "AppSplash",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "id",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "videoId",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": true,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "video",
        "kind": "object",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "SplashVideo",
        "nativeType": null,
        "relationName": "AppSplashToSplashVideo",
        "relationFromFields": [
          "videoId"
        ],
        "relationToFields": [
          "id"
        ],
        "relationOnDelete": "Restrict",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "updatedAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": true
      }
    ],
    "primaryKey": null,
    "uniqueFields": [],
    "uniqueIndexes": [],
    "isGenerated": false
  },
  {
    "name": "Admin",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "id",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": {
          "name": "uuid",
          "args": [
            4
          ]
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "email",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": true,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "name",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "passwordHash",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "active",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "Boolean",
        "nativeType": null,
        "default": true,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "superAdmin",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "Boolean",
        "nativeType": null,
        "default": false,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "failedAttempts",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "Int",
        "nativeType": null,
        "default": 0,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "lockedUntil",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "createdAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "DateTime",
        "nativeType": null,
        "default": {
          "name": "now",
          "args": []
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "updatedAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": true
      },
      {
        "name": "roles",
        "kind": "object",
        "isList": true,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "AdminRole",
        "nativeType": null,
        "relationName": "AdminToAdminRole",
        "relationFromFields": [],
        "relationToFields": [],
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "sessions",
        "kind": "object",
        "isList": true,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Session",
        "nativeType": null,
        "relationName": "AdminToSession",
        "relationFromFields": [],
        "relationToFields": [],
        "isGenerated": false,
        "isUpdatedAt": false
      }
    ],
    "primaryKey": null,
    "uniqueFields": [],
    "uniqueIndexes": [],
    "isGenerated": false
  },
  {
    "name": "Role",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "id",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": {
          "name": "uuid",
          "args": [
            4
          ]
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "name",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": true,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "permissions",
        "kind": "scalar",
        "isList": true,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "createdAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "DateTime",
        "nativeType": null,
        "default": {
          "name": "now",
          "args": []
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "updatedAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": true
      },
      {
        "name": "admins",
        "kind": "object",
        "isList": true,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "AdminRole",
        "nativeType": null,
        "relationName": "AdminRoleToRole",
        "relationFromFields": [],
        "relationToFields": [],
        "isGenerated": false,
        "isUpdatedAt": false
      }
    ],
    "primaryKey": null,
    "uniqueFields": [],
    "uniqueIndexes": [],
    "isGenerated": false
  },
  {
    "name": "AdminRole",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "adminId",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": true,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "roleId",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": true,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "admin",
        "kind": "object",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Admin",
        "nativeType": null,
        "relationName": "AdminToAdminRole",
        "relationFromFields": [
          "adminId"
        ],
        "relationToFields": [
          "id"
        ],
        "relationOnDelete": "Cascade",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "role",
        "kind": "object",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Role",
        "nativeType": null,
        "relationName": "AdminRoleToRole",
        "relationFromFields": [
          "roleId"
        ],
        "relationToFields": [
          "id"
        ],
        "relationOnDelete": "Restrict",
        "isGenerated": false,
        "isUpdatedAt": false
      }
    ],
    "primaryKey": {
      "name": null,
      "fields": [
        "adminId",
        "roleId"
      ]
    },
    "uniqueFields": [],
    "uniqueIndexes": [],
    "isGenerated": false
  },
  {
    "name": "Session",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "id",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": {
          "name": "uuid",
          "args": [
            4
          ]
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "adminId",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": true,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "admin",
        "kind": "object",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Admin",
        "nativeType": null,
        "relationName": "AdminToSession",
        "relationFromFields": [
          "adminId"
        ],
        "relationToFields": [
          "id"
        ],
        "relationOnDelete": "Cascade",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "refreshHash",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": true,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "expiresAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "revokedAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "createdAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "DateTime",
        "nativeType": null,
        "default": {
          "name": "now",
          "args": []
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "userAgent",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      }
    ],
    "primaryKey": null,
    "uniqueFields": [],
    "uniqueIndexes": [],
    "isGenerated": false
  },
  {
    "name": "AuditLog",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "id",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": {
          "name": "uuid",
          "args": [
            4
          ]
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "actorId",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "action",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "resourceId",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "details",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Json",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "createdAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "DateTime",
        "nativeType": null,
        "default": {
          "name": "now",
          "args": []
        },
        "isGenerated": false,
        "isUpdatedAt": false
      }
    ],
    "primaryKey": null,
    "uniqueFields": [],
    "uniqueIndexes": [],
    "isGenerated": false
  },
  {
    "name": "CaptainAccount",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "id",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": {
          "name": "uuid",
          "args": [
            4
          ]
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "firebaseUid",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": true,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "phone",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": true,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "username",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": true,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "passwordHash",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "name",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": "",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "email",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": "",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "city",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": "",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "online",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "Boolean",
        "nativeType": null,
        "default": false,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "latitude",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Float",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "longitude",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Float",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "locationAccuracy",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Float",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "locationUpdatedAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "kyc",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "Json",
        "nativeType": null,
        "default": "{}",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "vehicle",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "Json",
        "nativeType": null,
        "default": "{}",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "settings",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "Json",
        "nativeType": null,
        "default": "{\"language\":\"English\",\"notifications\":true,\"navigationApp\":\"Google Maps\"}",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "photoData",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "sessionVersion",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "Int",
        "nativeType": null,
        "default": 0,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "active",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "Boolean",
        "nativeType": null,
        "default": true,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "createdAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "DateTime",
        "nativeType": null,
        "default": {
          "name": "now",
          "args": []
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "tickets",
        "kind": "object",
        "isList": true,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "CaptainSupportTicket",
        "nativeType": null,
        "relationName": "CaptainAccountToCaptainSupportTicket",
        "relationFromFields": [],
        "relationToFields": [],
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "incidents",
        "kind": "object",
        "isList": true,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "CaptainIncident",
        "nativeType": null,
        "relationName": "CaptainAccountToCaptainIncident",
        "relationFromFields": [],
        "relationToFields": [],
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "documents",
        "kind": "object",
        "isList": true,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "CaptainDocument",
        "nativeType": null,
        "relationName": "CaptainAccountToCaptainDocument",
        "relationFromFields": [],
        "relationToFields": [],
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "gpayNumber",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "withdrawals",
        "kind": "object",
        "isList": true,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "CaptainWithdrawal",
        "nativeType": null,
        "relationName": "CaptainAccountToCaptainWithdrawal",
        "relationFromFields": [],
        "relationToFields": [],
        "isGenerated": false,
        "isUpdatedAt": false
      }
    ],
    "primaryKey": null,
    "uniqueFields": [],
    "uniqueIndexes": [],
    "isGenerated": false
  },
  {
    "name": "CaptainWithdrawal",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "id",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": {
          "name": "uuid",
          "args": [
            4
          ]
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "captainId",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": true,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "captain",
        "kind": "object",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "CaptainAccount",
        "nativeType": null,
        "relationName": "CaptainAccountToCaptainWithdrawal",
        "relationFromFields": [
          "captainId"
        ],
        "relationToFields": [
          "id"
        ],
        "relationOnDelete": "Cascade",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "environment",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "weekKey",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "amountPaise",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Int",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "gpayNumber",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "bankAccount",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "Json",
        "nativeType": null,
        "default": "{}",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "status",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": "requested",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "createdAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "DateTime",
        "nativeType": null,
        "default": {
          "name": "now",
          "args": []
        },
        "isGenerated": false,
        "isUpdatedAt": false
      }
    ],
    "primaryKey": null,
    "uniqueFields": [
      [
        "captainId",
        "environment",
        "weekKey"
      ]
    ],
    "uniqueIndexes": [
      {
        "name": null,
        "fields": [
          "captainId",
          "environment",
          "weekKey"
        ]
      }
    ],
    "isGenerated": false
  },
  {
    "name": "CaptainDocument",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "id",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": {
          "name": "uuid",
          "args": [
            4
          ]
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "captainId",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": true,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "captain",
        "kind": "object",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "CaptainAccount",
        "nativeType": null,
        "relationName": "CaptainAccountToCaptainDocument",
        "relationFromFields": [
          "captainId"
        ],
        "relationToFields": [
          "id"
        ],
        "relationOnDelete": "Cascade",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "kind",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "mimeType",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "content",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Bytes",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "createdAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "DateTime",
        "nativeType": null,
        "default": {
          "name": "now",
          "args": []
        },
        "isGenerated": false,
        "isUpdatedAt": false
      }
    ],
    "primaryKey": null,
    "uniqueFields": [],
    "uniqueIndexes": [],
    "isGenerated": false
  },
  {
    "name": "CaptainSupportTicket",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "id",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": {
          "name": "uuid",
          "args": [
            4
          ]
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "captainId",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": true,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "captain",
        "kind": "object",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "CaptainAccount",
        "nativeType": null,
        "relationName": "CaptainAccountToCaptainSupportTicket",
        "relationFromFields": [
          "captainId"
        ],
        "relationToFields": [
          "id"
        ],
        "relationOnDelete": "Cascade",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "subject",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "message",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "category",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "orderId",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "requestId",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "status",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": "open",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "createdAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "DateTime",
        "nativeType": null,
        "default": {
          "name": "now",
          "args": []
        },
        "isGenerated": false,
        "isUpdatedAt": false
      }
    ],
    "primaryKey": null,
    "uniqueFields": [
      [
        "captainId",
        "requestId"
      ]
    ],
    "uniqueIndexes": [
      {
        "name": null,
        "fields": [
          "captainId",
          "requestId"
        ]
      }
    ],
    "isGenerated": false
  },
  {
    "name": "CaptainIncident",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "id",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": {
          "name": "uuid",
          "args": [
            4
          ]
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "captainId",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": true,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "captain",
        "kind": "object",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "CaptainAccount",
        "nativeType": null,
        "relationName": "CaptainAccountToCaptainIncident",
        "relationFromFields": [
          "captainId"
        ],
        "relationToFields": [
          "id"
        ],
        "relationOnDelete": "Cascade",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "description",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "createdAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "DateTime",
        "nativeType": null,
        "default": {
          "name": "now",
          "args": []
        },
        "isGenerated": false,
        "isUpdatedAt": false
      }
    ],
    "primaryKey": null,
    "uniqueFields": [],
    "uniqueIndexes": [],
    "isGenerated": false
  },
  {
    "name": "MobileAccount",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "id",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": {
          "name": "uuid",
          "args": [
            4
          ]
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "firebaseUid",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": true,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "application",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "externalId",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "city",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "zone",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "vehicle",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "kycStatus",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": "NOT_SUBMITTED",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "availability",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": "OFFLINE",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "promotionalOptIn",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "Boolean",
        "nativeType": null,
        "default": false,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "active",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "Boolean",
        "nativeType": null,
        "default": true,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "createdAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "DateTime",
        "nativeType": null,
        "default": {
          "name": "now",
          "args": []
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "devices",
        "kind": "object",
        "isList": true,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DeviceToken",
        "nativeType": null,
        "relationName": "DeviceTokenToMobileAccount",
        "relationFromFields": [],
        "relationToFields": [],
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "notifications",
        "kind": "object",
        "isList": true,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "InAppNotification",
        "nativeType": null,
        "relationName": "InAppNotificationToMobileAccount",
        "relationFromFields": [],
        "relationToFields": [],
        "isGenerated": false,
        "isUpdatedAt": false
      }
    ],
    "primaryKey": null,
    "uniqueFields": [
      [
        "application",
        "externalId"
      ]
    ],
    "uniqueIndexes": [
      {
        "name": null,
        "fields": [
          "application",
          "externalId"
        ]
      }
    ],
    "isGenerated": false
  },
  {
    "name": "DeviceToken",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "id",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": {
          "name": "uuid",
          "args": [
            4
          ]
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "accountId",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": true,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "account",
        "kind": "object",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "MobileAccount",
        "nativeType": null,
        "relationName": "DeviceTokenToMobileAccount",
        "relationFromFields": [
          "accountId"
        ],
        "relationToFields": [
          "id"
        ],
        "relationOnDelete": "Cascade",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "token",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": true,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "platform",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "active",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "Boolean",
        "nativeType": null,
        "default": true,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "updatedAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": true
      },
      {
        "name": "submissions",
        "kind": "object",
        "isList": true,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "NotificationSubmission",
        "nativeType": null,
        "relationName": "DeviceTokenToNotificationSubmission",
        "relationFromFields": [],
        "relationToFields": [],
        "isGenerated": false,
        "isUpdatedAt": false
      }
    ],
    "primaryKey": null,
    "uniqueFields": [],
    "uniqueIndexes": [],
    "isGenerated": false
  },
  {
    "name": "NotificationMedia",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "id",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": {
          "name": "uuid",
          "args": [
            4
          ]
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "storagePath",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": true,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "url",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "width",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Int",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "height",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Int",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "bytes",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Int",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "createdBy",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "createdAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "DateTime",
        "nativeType": null,
        "default": {
          "name": "now",
          "args": []
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "campaigns",
        "kind": "object",
        "isList": true,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "NotificationCampaign",
        "nativeType": null,
        "relationName": "NotificationCampaignToNotificationMedia",
        "relationFromFields": [],
        "relationToFields": [],
        "isGenerated": false,
        "isUpdatedAt": false
      }
    ],
    "primaryKey": null,
    "uniqueFields": [],
    "uniqueIndexes": [],
    "isGenerated": false
  },
  {
    "name": "NotificationCampaign",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "repeatDaily",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "Boolean",
        "nativeType": null,
        "default": false,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "nextRepeatAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "id",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": {
          "name": "uuid",
          "args": [
            4
          ]
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "name",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "title",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "description",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "category",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "application",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "audience",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Json",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "destination",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "externalUrl",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "priority",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": "NORMAL",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "mediaId",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": true,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "media",
        "kind": "object",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "NotificationMedia",
        "nativeType": null,
        "relationName": "NotificationCampaignToNotificationMedia",
        "relationFromFields": [
          "mediaId"
        ],
        "relationToFields": [
          "id"
        ],
        "relationOnDelete": "Restrict",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "status",
        "kind": "enum",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "CampaignStatus",
        "nativeType": null,
        "default": "DRAFT",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "createdBy",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "approvedBy",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "scheduledAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "expiresAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "startedAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "sentAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "createdAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "DateTime",
        "nativeType": null,
        "default": {
          "name": "now",
          "args": []
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "updatedAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": true
      },
      {
        "name": "notifications",
        "kind": "object",
        "isList": true,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "InAppNotification",
        "nativeType": null,
        "relationName": "InAppNotificationToNotificationCampaign",
        "relationFromFields": [],
        "relationToFields": [],
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "submissions",
        "kind": "object",
        "isList": true,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "NotificationSubmission",
        "nativeType": null,
        "relationName": "NotificationCampaignToNotificationSubmission",
        "relationFromFields": [],
        "relationToFields": [],
        "isGenerated": false,
        "isUpdatedAt": false
      }
    ],
    "primaryKey": null,
    "uniqueFields": [],
    "uniqueIndexes": [],
    "isGenerated": false
  },
  {
    "name": "InAppNotification",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "id",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": {
          "name": "uuid",
          "args": [
            4
          ]
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "campaignId",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": true,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "campaign",
        "kind": "object",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "NotificationCampaign",
        "nativeType": null,
        "relationName": "InAppNotificationToNotificationCampaign",
        "relationFromFields": [
          "campaignId"
        ],
        "relationToFields": [
          "id"
        ],
        "relationOnDelete": "Restrict",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "accountId",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": true,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "account",
        "kind": "object",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "MobileAccount",
        "nativeType": null,
        "relationName": "InAppNotificationToMobileAccount",
        "relationFromFields": [
          "accountId"
        ],
        "relationToFields": [
          "id"
        ],
        "relationOnDelete": "Cascade",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "readAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "openedAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "clickedAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "createdAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "DateTime",
        "nativeType": null,
        "default": {
          "name": "now",
          "args": []
        },
        "isGenerated": false,
        "isUpdatedAt": false
      }
    ],
    "primaryKey": null,
    "uniqueFields": [
      [
        "campaignId",
        "accountId"
      ]
    ],
    "uniqueIndexes": [
      {
        "name": null,
        "fields": [
          "campaignId",
          "accountId"
        ]
      }
    ],
    "isGenerated": false
  },
  {
    "name": "NotificationSubmission",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "id",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": {
          "name": "uuid",
          "args": [
            4
          ]
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "campaignId",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": true,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "campaign",
        "kind": "object",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "NotificationCampaign",
        "nativeType": null,
        "relationName": "NotificationCampaignToNotificationSubmission",
        "relationFromFields": [
          "campaignId"
        ],
        "relationToFields": [
          "id"
        ],
        "relationOnDelete": "Restrict",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "deviceId",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": true,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "device",
        "kind": "object",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DeviceToken",
        "nativeType": null,
        "relationName": "DeviceTokenToNotificationSubmission",
        "relationFromFields": [
          "deviceId"
        ],
        "relationToFields": [
          "id"
        ],
        "relationOnDelete": "Restrict",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "status",
        "kind": "enum",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "SubmissionStatus",
        "nativeType": null,
        "default": "PENDING",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "providerId",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "errorCode",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "attemptedAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "createdAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "DateTime",
        "nativeType": null,
        "default": {
          "name": "now",
          "args": []
        },
        "isGenerated": false,
        "isUpdatedAt": false
      }
    ],
    "primaryKey": null,
    "uniqueFields": [
      [
        "campaignId",
        "deviceId"
      ]
    ],
    "uniqueIndexes": [
      {
        "name": null,
        "fields": [
          "campaignId",
          "deviceId"
        ]
      }
    ],
    "isGenerated": false
  },
  {
    "name": "DemoWorkspace",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "id",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "data",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Json",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "updatedAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": true
      }
    ],
    "primaryKey": null,
    "uniqueFields": [],
    "uniqueIndexes": [],
    "isGenerated": false
  },
  {
    "name": "DeliveryQuote",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "id",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": {
          "name": "uuid",
          "args": [
            4
          ]
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "environment",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "pickup",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Json",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "dropoff",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Json",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "distanceMeters",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Int",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "durationSeconds",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Int",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "pickupEtaMinutes",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Int",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "farePaise",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Int",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "captainFeePaise",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Int",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "incentivePaise",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "Int",
        "nativeType": null,
        "default": 0,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "distanceSource",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "pricingVersion",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Int",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "expiresAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "createdAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "DateTime",
        "nativeType": null,
        "default": {
          "name": "now",
          "args": []
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "order",
        "kind": "object",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DeliveryOrder",
        "nativeType": null,
        "relationName": "DeliveryOrderToDeliveryQuote",
        "relationFromFields": [],
        "relationToFields": [],
        "isGenerated": false,
        "isUpdatedAt": false
      }
    ],
    "primaryKey": null,
    "uniqueFields": [],
    "uniqueIndexes": [],
    "isGenerated": false
  },
  {
    "name": "DeliveryOrder",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "id",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": {
          "name": "uuid",
          "args": [
            4
          ]
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "environment",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "externalOrderId",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "requestHash",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "quoteId",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": true,
        "isId": false,
        "isReadOnly": true,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "quote",
        "kind": "object",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DeliveryQuote",
        "nativeType": null,
        "relationName": "DeliveryOrderToDeliveryQuote",
        "relationFromFields": [
          "quoteId"
        ],
        "relationToFields": [
          "id"
        ],
        "relationOnDelete": "Restrict",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "pickup",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Json",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "dropoff",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Json",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "status",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": "requested",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "version",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "Int",
        "nativeType": null,
        "default": 0,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "captainId",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "captain",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Json",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "activeCaptainKey",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": true,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "trackingToken",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": true,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "assignmentDeadline",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "failureReason",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "pickupAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "deliveredAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "createdAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "DateTime",
        "nativeType": null,
        "default": {
          "name": "now",
          "args": []
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "updatedAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": true
      },
      {
        "name": "events",
        "kind": "object",
        "isList": true,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DeliveryEvent",
        "nativeType": null,
        "relationName": "DeliveryEventToDeliveryOrder",
        "relationFromFields": [],
        "relationToFields": [],
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "photos",
        "kind": "object",
        "isList": true,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DeliveryPhoto",
        "nativeType": null,
        "relationName": "DeliveryOrderToDeliveryPhoto",
        "relationFromFields": [],
        "relationToFields": [],
        "isGenerated": false,
        "isUpdatedAt": false
      }
    ],
    "primaryKey": null,
    "uniqueFields": [
      [
        "environment",
        "externalOrderId"
      ]
    ],
    "uniqueIndexes": [
      {
        "name": null,
        "fields": [
          "environment",
          "externalOrderId"
        ]
      }
    ],
    "isGenerated": false
  },
  {
    "name": "DeliveryPhoto",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "id",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": {
          "name": "uuid",
          "args": [
            4
          ]
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "orderId",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": true,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "order",
        "kind": "object",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DeliveryOrder",
        "nativeType": null,
        "relationName": "DeliveryOrderToDeliveryPhoto",
        "relationFromFields": [
          "orderId"
        ],
        "relationToFields": [
          "id"
        ],
        "relationOnDelete": "Restrict",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "stage",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "content",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Bytes",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "createdAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "DateTime",
        "nativeType": null,
        "default": {
          "name": "now",
          "args": []
        },
        "isGenerated": false,
        "isUpdatedAt": false
      }
    ],
    "primaryKey": null,
    "uniqueFields": [
      [
        "orderId",
        "stage"
      ]
    ],
    "uniqueIndexes": [
      {
        "name": null,
        "fields": [
          "orderId",
          "stage"
        ]
      }
    ],
    "isGenerated": false
  },
  {
    "name": "DeliveryEvent",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "id",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "String",
        "nativeType": null,
        "default": {
          "name": "uuid",
          "args": [
            4
          ]
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "orderId",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": true,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "order",
        "kind": "object",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DeliveryOrder",
        "nativeType": null,
        "relationName": "DeliveryEventToDeliveryOrder",
        "relationFromFields": [
          "orderId"
        ],
        "relationToFields": [
          "id"
        ],
        "relationOnDelete": "Restrict",
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "version",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Int",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "environment",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "type",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "payload",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Json",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "createdAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "DateTime",
        "nativeType": null,
        "default": {
          "name": "now",
          "args": []
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "deliveredAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "attempts",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "Int",
        "nativeType": null,
        "default": 0,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "nextAttemptAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "DateTime",
        "nativeType": null,
        "default": {
          "name": "now",
          "args": []
        },
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "lastError",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      }
    ],
    "primaryKey": null,
    "uniqueFields": [
      [
        "orderId",
        "version"
      ]
    ],
    "uniqueIndexes": [
      {
        "name": null,
        "fields": [
          "orderId",
          "version"
        ]
      }
    ],
    "isGenerated": false
  },
  {
    "name": "DeliveryBridgeNonce",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "id",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "expiresAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      }
    ],
    "primaryKey": null,
    "uniqueFields": [],
    "uniqueIndexes": [],
    "isGenerated": false
  },
  {
    "name": "DeliveryPricing",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "environment",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "enabled",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "Boolean",
        "nativeType": null,
        "default": false,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "baseFeePaise",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Int",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "includedMeters",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Int",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "perKmPaise",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Int",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "minimumFeePaise",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Int",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "commissionPercent",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Float",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "nightChargePaise",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "Int",
        "nativeType": null,
        "default": 0,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "incentivePaise",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "Int",
        "nativeType": null,
        "default": 0,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "taxIncluded",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "Boolean",
        "nativeType": null,
        "default": false,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "version",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "Int",
        "nativeType": null,
        "default": 1,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "updatedAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": true
      }
    ],
    "primaryKey": null,
    "uniqueFields": [],
    "uniqueIndexes": [],
    "isGenerated": false
  },
  {
    "name": "DeliveryDispatchSettings",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "environment",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "radiusEnabled",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "Boolean",
        "nativeType": null,
        "default": true,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "radiusMeters",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "Int",
        "nativeType": null,
        "default": 5000,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "updatedAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": true
      }
    ],
    "primaryKey": null,
    "uniqueFields": [],
    "uniqueIndexes": [],
    "isGenerated": false
  },
  {
    "name": "PartnerApiConnection",
    "dbName": null,
    "schema": null,
    "fields": [
      {
        "name": "environment",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": true,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "settings",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Json",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "encryptedCredential",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "revision",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": true,
        "type": "Int",
        "nativeType": null,
        "default": 1,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "lastTestAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "lastTestOk",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "Boolean",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "lastTestMessage",
        "kind": "scalar",
        "isList": false,
        "isRequired": false,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "String",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": false
      },
      {
        "name": "updatedAt",
        "kind": "scalar",
        "isList": false,
        "isRequired": true,
        "isUnique": false,
        "isId": false,
        "isReadOnly": false,
        "hasDefaultValue": false,
        "type": "DateTime",
        "nativeType": null,
        "isGenerated": false,
        "isUpdatedAt": true
      }
    ],
    "primaryKey": null,
    "uniqueFields": [],
    "uniqueIndexes": [],
    "isGenerated": false
  }
] as unknown as (typeof Prisma.dmmf.datamodel.models);
