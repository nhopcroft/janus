"use strict";

const { createHandler } = require("./handler");
const { DynamoDBClient, ScanCommand } = require("@aws-sdk/client-dynamodb");
const { createServiceReader } = require("./services");
const config = require("./config.json");
const database = new DynamoDBClient({ region: config.region, maxAttempts: 1 });

exports.handler = createHandler(config, {
  readServices: createServiceReader(
    (input, signal) => database.send(new ScanCommand(input), { abortSignal: signal }),
    config.service_table,
    config.site_url,
  ),
});
