module Bundler
  class Injector
    module ClassicRemover
      # @param [Array] gems            Array of names of gems to be removed.
      # @param [Pathname] gemfile_path The Gemfile from which to remove dependencies.
      def remove_gems_from_gemfile(gems, gemfile_path)
        patterns = /gem\s+(['"])#{Regexp.union(gems)}\1|gem\s*\((['"])#{Regexp.union(gems)}\2.*\)/
        new_gemfile = []
        multiline_removal = false
        File.readlines(gemfile_path).each do |line|
          match_data = line.match(patterns)
          if match_data && is_not_within_comment?(line, match_data)
            multiline_removal = line.rstrip.end_with?(",")
            # skip lines which match the regex
            next
          end

          # skip followup lines until line does not end with ','
          new_gemfile << line unless multiline_removal
          multiline_removal = line.rstrip.end_with?(",") if multiline_removal
        end

        # remove line \n and append them with other strings
        new_gemfile.each_with_index do |_line, index|
          if new_gemfile[index + 1] == "\n"
            new_gemfile[index] += new_gemfile[index + 1]
            new_gemfile.delete_at(index + 1)
          end
        end

        %w[group source env install_if].each {|block| remove_nested_blocks(new_gemfile, block) }

        new_gemfile.join.chomp
      end

      # @param [String] line          Individual line of gemfile content.
      # @param [MatchData] match_data Data about Regex match.
      def is_not_within_comment?(line, match_data)
        match_start_index = match_data.offset(0).first
        !line[0..match_start_index].include?("#")
      end

      # @param [Array] gemfile       Array of gemfile contents.
      # @param [String] block_name   Name of block name to look for.
      def remove_nested_blocks(gemfile, block_name)
        nested_blocks = 0

        # count number of nested blocks
        gemfile.each_with_index {|line, index| nested_blocks += 1 if !gemfile[index + 1].nil? && gemfile[index + 1].include?(block_name) && line.include?(block_name) }

        while nested_blocks >= 0
          nested_blocks -= 1

          gemfile.each_with_index do |line, index|
            next unless !line.nil? && line.strip.start_with?(block_name)
            if /^\s*end\s*$/.match?(gemfile[index + 1])
              gemfile[index] = nil
              gemfile[index + 1] = nil
            end
          end

          gemfile.compact!
        end
      end
    end

    include(ClassicRemover)
  end
end
