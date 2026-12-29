#!/bin/bash

set -o errexit

cd $SCRIPTS_FOLDER

if [ -n "${MONGO_URL:-}" ]; then # Check for MongoDB connection if MONGO_URL is set
	# Poll until we can successfully connect to MongoDB
	echo 'Connecting to MongoDB...'
	node <<- 'EOJS'
	const dns = require('dns');
	const net = require('net');

	const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

	async function resolveTargets() {
		const url = process.env.MONGO_URL;
		if (url.startsWith('mongodb+srv://')) {
			const hostname = url.slice('mongodb+srv://'.length).split(/[/?]/)[0].split('@').pop();
			const records = await dns.promises.resolveSrv(`_mongodb._tcp.${hostname}`);
			return records.map((record) => ({ host: record.name, port: record.port || 27017 }));
		}

		const rest = url.replace(/^mongodb:\/\//, '');
		const hosts = rest.split(/[/?]/)[0].split(',');
		return hosts.map((entry) => {
			const hostPort = entry.slice(entry.lastIndexOf('@') + 1);
			const match = hostPort.match(/^\[([^\]]+)\](?::(\d+))?$/) || hostPort.match(/^([^:]+)(?::(\d+))?$/);
			return { host: match[1], port: Number(match[2] || 27017) };
		});
	}

	function tryConnect({ host, port }) {
		return new Promise((resolve) => {
			const socket = net.createConnection({ host, port });
			const finish = (connected, error) => {
				socket.destroy();
				resolve({ connected, error });
			};
			socket.setTimeout(2000, () => finish(false, new Error(`Timed out connecting to ${host}:${port}`)));
			socket.once('connect', () => finish(true));
			socket.once('error', (error) => finish(false, error));
		});
	}

	(async () => {
		while (true) {
			let targets;
			try {
				targets = await resolveTargets();
			} catch (error) {
				console.error(error);
				await sleep(1000);
				continue;
			}

			for (const target of targets) {
				const result = await tryConnect(target);
				if (result.connected) {
					console.log('Successfully connected to MongoDB');
					process.exit(0);
				}
				console.error(result.error);
			}
			await sleep(1000);
		}
	})();
	EOJS
fi
