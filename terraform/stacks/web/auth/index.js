"use strict";

const { createHandler } = require("./handler");
const { DynamoDBClient, ScanCommand } = require("@aws-sdk/client-dynamodb");
const config = require("./config.json");
const database = new DynamoDBClient({ region: config.region, maxAttempts: 1 });

exports.handler = createHandler(config, {});
