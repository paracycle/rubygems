module Bundler
  class Injector
    module PrismRemover
      class RemovalNodeCollector < Prism::Visitor
        attr_reader :nodes_to_remove

        def initialize(gems_to_remove, blocks_to_process)
          @gems_to_remove = gems_to_remove
          @blocks_to_process = blocks_to_process
          @nodes_to_remove = []
        end

        def visit_call_node(node)
          # Call super first so we start collecting the deepest nodes first.
          super

          if @blocks_to_process.include?(node.name)
            # Match empty block nodes
            return unless node.block

            body_nodes = node.block.body&.body || []

            if body_nodes.length == 0
              # If the block is empty, we can remove this node
              @nodes_to_remove << node
            else
              non_removed_body_nodes = body_nodes - @nodes_to_remove
              if non_removed_body_nodes.empty?
                # If all the body nodes are already removed,
                # we can clear those for removal and remove just this node.
                # This will work, since this node contains the other ones.
                @nodes_to_remove = @nodes_to_remove - body_nodes
                @nodes_to_remove << node
              end
            end
          elsif node.name == :gem
            # Match gem nodes
            name_argument = node.arguments.arguments.first
            return unless Prism::StringNode === name_argument && @gems_to_remove.include?(name_argument.content_loc.slice)
            @nodes_to_remove << node
          end
        end
      end

      def remove_gems_from_gemfile(gems, gemfile_path)
        file_contents = File.read(gemfile_path)

        result = Prism.parse(file_contents)
        visitor = RemovalNodeCollector.new(gems, %i[group source env install_if])
        visitor.visit(result.value)
        visitor.nodes_to_remove.reverse_each do |node|
          line_start = result.source.line_start(node.location.start_offset)
          line_end = result.source.line_end(node.location.end_offset)
          file_contents.bytesplice(line_start...line_end, "")
        end

        file_contents.chomp('')
      end
    end

    include(PrismRemover)
  end
end
