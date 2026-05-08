import { Compiler } from "@medusajs/framework/build-tools"
import { ContainerRegistrationKeys } from "@medusajs/framework/utils"
import { initializeContainer } from "../../loaders"

export default async function buildBackend({
  directory,
}: {
  directory: string
}) {
  const container = await initializeContainer(directory, {
    skipDbConnection: true,
    throwOnError: false,
  })
  const logger = container.resolve(ContainerRegistrationKeys.LOGGER)

  const compiler = new Compiler(directory, logger)
  const tsConfig = await compiler.loadTSConfigFile()
  if (!tsConfig) {
    logger.error("Unable to load TypeScript config for backend build")
    process.exit(1)
  }

  const ok = await compiler.buildAppBackend(tsConfig)
  process.exit(ok ? 0 : 1)
}
